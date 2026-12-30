import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:tenun_pro/tenun_pro.dart';

import 'globe_sqlite_offline_tile_pack_metadata_store.dart';
import 'globe_sqlite_tile_payload_store.dart';

/// Public, non-secret view of a durable offline-pack operation lease.
class GlobeSqliteOfflineTilePackLeaseInfo {
  const GlobeSqliteOfflineTilePackLeaseInfo({
    required this.packId,
    required this.fencingToken,
    required this.expiresAt,
    required this.isHeld,
    required this.isExpired,
  });

  final String packId;
  final int fencingToken;
  final DateTime? expiresAt;
  final bool isHeld;
  final bool isExpired;
}

class _GlobeSqlitePackLeaseContext {
  const _GlobeSqlitePackLeaseContext({
    required this.packId,
    required this.token,
    required this.fencingToken,
  });

  final String packId;
  final String token;
  final int fencingToken;
}

/// SQLite offline-pack adapter with pack-level atomic lifecycle operations
/// and cross-connection durable operation leases.
///
/// Manifest replacement and stale-reference cleanup share one SQLite
/// transaction. Pack deletion removes manifest metadata and owner references
/// in one transaction. Tile writes are individually atomic and validate the
/// current manifest inside the same transaction as the payload/reference write.
/// A lease is acquired before a manager operation starts, renewed while it is
/// active, and fenced at every mutation so an expired worker cannot commit
/// after another connection has taken ownership.
class GlobeSqliteOfflineTilePackStore
    implements
        GlobeOfflineTilePackCatalog,
        GlobeOfflineTilePackAtomicWriter,
        GlobeOfflineTilePackOperationCoordinator,
        GlobeOfflineTilePackTileReconciler,
        GlobeTransactionalOfflineTilePackStore,
        GlobeOfflineTilePackJournalStore {
  GlobeSqliteOfflineTilePackStore(
    this.payloadStore, {
    this.leaseDuration = const Duration(seconds: 30),
    this.leasePollInterval = const Duration(milliseconds: 100),
    Duration? leaseRenewalInterval,
  })  : metadataStore = GlobeSqliteOfflineTilePackMetadataStore(payloadStore),
        leaseRenewalInterval = leaseRenewalInterval ??
            Duration(milliseconds: leaseDuration.inMilliseconds ~/ 3) {
    if (leaseDuration <= Duration.zero ||
        leasePollInterval <= Duration.zero ||
        this.leaseRenewalInterval <= Duration.zero ||
        this.leaseRenewalInterval >= leaseDuration) {
      throw ArgumentError(
        'Lease duration and poll interval must be positive; renewal interval '
        'must be positive and shorter than the lease duration.',
      );
    }
  }

  final GlobeSqliteTilePayloadStore payloadStore;
  final GlobeSqliteOfflineTilePackMetadataStore metadataStore;
  final Duration leaseDuration;
  final Duration leasePollInterval;
  final Duration leaseRenewalInterval;

  static final Object _leaseZoneKey = Object();
  final Map<String, Future<void>> _tails = {};

  Database get _database => payloadStore.database;

  String _owner(String packId) => 'offline-pack:$packId';

  String _newLeaseToken() {
    final random = math.Random.secure();
    return List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  void _assertLease(Database database, String packId) {
    final context = Zone.current[_leaseZoneKey];
    if (context is! _GlobeSqlitePackLeaseContext ||
        context.packId != packId) {
      return;
    }
    final rows = database.select(
      'SELECT lease_token, fencing_token, expires_at_ms '
      'FROM globe_offline_tile_pack_leases WHERE pack_id = ?',
      [packId],
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    if (rows.isEmpty ||
        rows.single['lease_token'] != context.token ||
        rows.single['fencing_token'] != context.fencingToken ||
        (rows.single['expires_at_ms'] as int) <= now) {
      throw StateError(
        'Offline tile-pack lease for "$packId" was lost or fenced by a newer operation.',
      );
    }
  }

  bool _renewLease(_GlobeSqlitePackLeaseContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return payloadStore.runInTransaction((database) {
      database.execute('''
        UPDATE globe_offline_tile_pack_leases
        SET expires_at_ms = ?, updated_at_ms = ?
        WHERE pack_id = ? AND lease_token = ? AND fencing_token = ?
          AND expires_at_ms > ?
      ''', [
        now + leaseDuration.inMilliseconds,
        now,
        context.packId,
        context.token,
        context.fencingToken,
        now,
      ]);
      return database.updatedRows == 1;
    });
  }

  bool _leaseIsCurrent(_GlobeSqlitePackLeaseContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final rows = _database.select(
      'SELECT lease_token, fencing_token, expires_at_ms '
      'FROM globe_offline_tile_pack_leases WHERE pack_id = ?',
      [context.packId],
    );
    return rows.isNotEmpty &&
        rows.single['lease_token'] == context.token &&
        rows.single['fencing_token'] == context.fencingToken &&
        (rows.single['expires_at_ms'] as int) > now;
  }

  void _releaseLease(_GlobeSqlitePackLeaseContext context) {
    payloadStore.runInTransaction((database) {
      final hasManifest = database.select(
        'SELECT 1 FROM globe_offline_tile_pack_manifests WHERE pack_id = ?',
        [context.packId],
      ).isNotEmpty;
      if (hasManifest) {
        database.execute('''
          UPDATE globe_offline_tile_pack_leases
          SET lease_token = NULL, expires_at_ms = 0, updated_at_ms = ?
          WHERE pack_id = ? AND lease_token = ? AND fencing_token = ?
        ''', [
          DateTime.now().millisecondsSinceEpoch,
          context.packId,
          context.token,
          context.fencingToken,
        ]);
      } else {
        database.execute('''
          DELETE FROM globe_offline_tile_pack_leases
          WHERE pack_id = ? AND lease_token = ? AND fencing_token = ?
        ''', [context.packId, context.token, context.fencingToken]);
      }
    });
  }

  /// Returns current lease state without exposing the secret lease token.
  GlobeSqliteOfflineTilePackLeaseInfo inspectLease(String packId) {
    final rows = _database.select(
      'SELECT fencing_token, lease_token, expires_at_ms '
      'FROM globe_offline_tile_pack_leases WHERE pack_id = ?',
      [packId],
    );
    if (rows.isEmpty) {
      return GlobeSqliteOfflineTilePackLeaseInfo(
        packId: packId,
        fencingToken: 0,
        expiresAt: null,
        isHeld: false,
        isExpired: false,
      );
    }
    final row = rows.single;
    final token = row['lease_token'] as String?;
    final expiresAtMs = row['expires_at_ms'] as int;
    final expired = token != null &&
        expiresAtMs <= DateTime.now().millisecondsSinceEpoch;
    return GlobeSqliteOfflineTilePackLeaseInfo(
      packId: packId,
      fencingToken: row['fencing_token'] as int,
      expiresAt: token == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(expiresAtMs),
      isHeld: token != null && !expired,
      isExpired: expired,
    );
  }

  Future<T> _runWithDurableLease<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    final token = _newLeaseToken();
    _GlobeSqlitePackLeaseContext? acquiredContext;
    while (acquiredContext == null) {
      final acquired = payloadStore.runInTransaction((database) {
        final rows = database.select(
          'SELECT lease_token, fencing_token, expires_at_ms '
          'FROM globe_offline_tile_pack_leases WHERE pack_id = ?',
          [packId],
        );
        final now = DateTime.now().millisecondsSinceEpoch;
        if (rows.isEmpty) {
          database.execute('''
            INSERT INTO globe_offline_tile_pack_leases
              (pack_id, lease_token, fencing_token, expires_at_ms, updated_at_ms)
            VALUES (?, ?, 1, ?, ?)
          ''', [
            packId,
            token,
            now + leaseDuration.inMilliseconds,
            now,
          ]);
          acquiredContext = _GlobeSqlitePackLeaseContext(
            packId: packId,
            token: token,
            fencingToken: 1,
          );
          return true;
        }
        final row = rows.single;
        final currentToken = row['lease_token'] as String?;
        final expiry = row['expires_at_ms'] as int;
        if (currentToken != null && expiry > now) return false;
        final nextFence = (row['fencing_token'] as int) + 1;
        database.execute('''
          UPDATE globe_offline_tile_pack_leases
          SET lease_token = ?, fencing_token = ?,
              expires_at_ms = ?, updated_at_ms = ?
          WHERE pack_id = ? AND
            (lease_token IS NULL OR expires_at_ms <= ?)
        ''', [
          token,
          nextFence,
          now + leaseDuration.inMilliseconds,
          now,
          packId,
          now,
        ]);
        if (database.updatedRows != 1) return false;
        acquiredContext = _GlobeSqlitePackLeaseContext(
          packId: packId,
          token: token,
          fencingToken: nextFence,
        );
        return true;
      });
      if (!acquired) await Future<void>.delayed(leasePollInterval);
    }

    var leaseLost = false;
    var renewing = false;
    final context = acquiredContext!;
    final timer = Timer.periodic(leaseRenewalInterval, (_) {
      if (renewing || leaseLost) return;
      renewing = true;
      try {
        if (!_renewLease(context)) leaseLost = true;
      } catch (_) {
        leaseLost = true;
      } finally {
        renewing = false;
      }
    });
    try {
      final result = await runZoned<Future<T>>(
        operation,
        zoneValues: <Object, Object>{_leaseZoneKey: context},
      );
      if (leaseLost || !_leaseIsCurrent(context)) {
        throw StateError(
          'Offline tile-pack lease for "$packId" expired or was superseded.',
        );
      }
      return result;
    } finally {
      timer.cancel();
      _releaseLease(context);
    }
  }

  String _payloadKey(String sourceId, GlobeTileCoordinate tile) =>
      '$sourceId/${tile.zoom}/${tile.x}/${tile.y}';

  GlobeOfflineTilePackManifest _manifestInTransaction(
    Database database,
    String packId,
  ) {
    final rows = database.select(
      'SELECT manifest_json FROM globe_offline_tile_pack_manifests '
      'WHERE pack_id = ?',
      [packId],
    );
    if (rows.isEmpty) {
      throw StateError('Offline tile pack "$packId" does not exist.');
    }
    final manifest = GlobeSqliteOfflineTilePackMetadataStore.decodeManifest(
      rows.single['manifest_json'] as String,
    );
    if (manifest.packId != packId) {
      throw const FormatException('Manifest key does not match stored pack id.');
    }
    return manifest;
  }

  void _writeReferenceInTransaction(
    Database database, {
    required String ownerId,
    required String payloadKey,
    required Uint8List bytes,
  }) {
    final rows = database.select(
      'SELECT payload FROM globe_tile_payloads WHERE payload_key = ?',
      [payloadKey],
    );
    if (rows.isEmpty) {
      database.execute(
        'INSERT INTO globe_tile_payloads(payload_key, payload, byte_length) '
        'VALUES (?, ?, ?)',
        [payloadKey, bytes, bytes.length],
      );
    } else {
      final existing = rows.single['payload'];
      final existingBytes = existing is Uint8List
          ? existing
          : Uint8List.fromList((existing as List<int>));
      if (existingBytes.length != bytes.length) {
        throw StateError('Payload key collision for "$payloadKey".');
      }
      for (var i = 0; i < bytes.length; i++) {
        if (existingBytes[i] != bytes[i]) {
          throw StateError('Payload key collision for "$payloadKey".');
        }
      }
    }
    database.execute('''
      INSERT INTO globe_tile_payload_owners(owner_id, payload_key)
      VALUES (?, ?)
      ON CONFLICT(owner_id, payload_key) DO NOTHING
    ''', [ownerId, payloadKey]);
  }

  void _removeOwnerInTransaction(Database database, String ownerId) {
    final keys = database.select(
      'SELECT payload_key FROM globe_tile_payload_owners WHERE owner_id = ?',
      [ownerId],
    ).map((row) => row['payload_key'] as String).toList(growable: false);
    database.execute(
      'DELETE FROM globe_tile_payload_owners WHERE owner_id = ?',
      [ownerId],
    );
    for (final key in keys) {
      database.execute('''
        DELETE FROM globe_tile_payloads
        WHERE payload_key = ? AND NOT EXISTS (
          SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
        )
      ''', [key, key]);
    }
  }

  @override
  /// Runs [operation] under a renewable, cross-connection pack lease.
  ///
  /// A monotonically increasing fencing token prevents a worker whose lease
  /// expired from committing mutations after a newer owner takes over.
  @override
  Future<T> runExclusive<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    if (packId.trim().isEmpty) {
      throw ArgumentError.value(packId, 'packId', 'Must not be empty.');
    }
    final currentLease = Zone.current[_leaseZoneKey];
    if (currentLease is _GlobeSqlitePackLeaseContext &&
        currentLease.packId == packId) {
      _assertLease(_database, packId);
      return operation();
    }
    final previous = _tails[packId] ?? Future<void>.value();
    final gate = Completer<void>();
    _tails[packId] = gate.future;
    await previous;
    try {
      return await _runWithDurableLease(packId, operation);
    } finally {
      gate.complete();
      if (identical(_tails[packId], gate.future)) _tails.remove(packId);
    }
  }

  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) =>
      replaceManifestAtomically(manifest);

  @override
  Future<void> replaceManifestAtomically(
    GlobeOfflineTilePackManifest manifest,
  ) async {
    final leaseContext = Zone.current[_leaseZoneKey];
    if (leaseContext is! _GlobeSqlitePackLeaseContext ||
        leaseContext.packId != manifest.packId) {
      await runExclusive(
        manifest.packId,
        () => replaceManifestAtomically(manifest),
      );
      return;
    }
    final json = GlobeSqliteOfflineTilePackMetadataStore.encodeManifest(
      manifest,
    );
    final encoded = jsonEncode(json);
    final owner = _owner(manifest.packId);
    final retainedKeys = manifest.tiles
        .map((tile) => _payloadKey(manifest.sourceId, tile))
        .toSet();
    payloadStore.runInTransaction((database) {
      _assertLease(database, manifest.packId);
      database.execute('''
        INSERT INTO globe_offline_tile_pack_manifests
          (pack_id, manifest_json, created_at)
        VALUES (?, ?, ?)
        ON CONFLICT(pack_id) DO UPDATE SET
          manifest_json = excluded.manifest_json,
          created_at = excluded.created_at
      ''', [
        manifest.packId,
        encoded,
        manifest.createdAt.toUtc().toIso8601String(),
      ]);
      final existing = database.select(
        'SELECT payload_key FROM globe_tile_payload_owners WHERE owner_id = ?',
        [owner],
      ).map((row) => row['payload_key'] as String).toList(growable: false);
      for (final key in existing) {
        if (retainedKeys.contains(key)) continue;
        database.execute(
          'DELETE FROM globe_tile_payload_owners '
          'WHERE owner_id = ? AND payload_key = ?',
          [owner, key],
        );
        database.execute('''
          DELETE FROM globe_tile_payloads
          WHERE payload_key = ? AND NOT EXISTS (
            SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
          )
        ''', [key, key]);
      }
    });
  }

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) =>
      metadataStore.readManifest(packId);

  @override
  Future<List<GlobeOfflineTilePackManifest>> listManifests() =>
      metadataStore.listManifests();

  @override
  Future<void> writeTile(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) =>
      writeTileAtomically(packId, coordinate, bytes);

  @override
  Future<void> writeTileAtomically(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) async {
    final leaseContext = Zone.current[_leaseZoneKey];
    if (leaseContext is! _GlobeSqlitePackLeaseContext ||
        leaseContext.packId != packId) {
      await runExclusive(
        packId,
        () => writeTileAtomically(packId, coordinate, bytes),
      );
      return;
    }
    payloadStore.runInTransaction((database) {
      _assertLease(database, packId);
      final manifest = _manifestInTransaction(database, packId);
      if (!manifest.tiles.contains(coordinate)) {
        throw ArgumentError.value(
          coordinate,
          'coordinate',
          'Tile is not part of the offline pack manifest.',
        );
      }
      _writeReferenceInTransaction(
        database,
        ownerId: _owner(packId),
        payloadKey: _payloadKey(manifest.sourceId, coordinate),
        bytes: Uint8List.fromList(bytes),
      );
    });
  }

  @override
  Future<Uint8List?> readTile(
    String packId,
    GlobeTileCoordinate coordinate,
  ) async {
    final manifest = await metadataStore.readManifest(packId);
    if (manifest == null || !manifest.tiles.contains(coordinate)) return null;
    final key = _payloadKey(manifest.sourceId, coordinate);
    final rows = _database.select('''
      SELECT p.payload
      FROM globe_tile_payloads p
      INNER JOIN globe_tile_payload_owners r ON r.payload_key = p.payload_key
      WHERE r.owner_id = ? AND r.payload_key = ?
    ''', [_owner(packId), key]);
    if (rows.isEmpty) return null;
    final value = rows.single['payload'];
    return value is Uint8List
        ? Uint8List.fromList(value)
        : Uint8List.fromList(value as List<int>);
  }

  @override
  Future<void> deletePack(String packId) => deletePackAtomically(packId);

  static Map<String, Object?> _encodeJournal(
    GlobeOfflineTilePackJournal journal,
  ) =>
      <String, Object?>{
        'formatVersion': 1,
        'manifest': GlobeSqliteOfflineTilePackMetadataStore.encodeManifest(
          journal.manifest,
        ),
        'status': journal.status.name,
        'committedTiles': journal.committedTiles
            .map((tile) => <String, Object?>{
                  'zoom': tile.zoom,
                  'x': tile.x,
                  'y': tile.y,
                })
            .toList(growable: false),
        'updatedAt': journal.updatedAt.toUtc().toIso8601String(),
      };

  static GlobeOfflineTilePackJournal _decodeJournal(
    String encoded, {
    required String expectedPackId,
  }) {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic> || decoded['formatVersion'] != 1) {
      throw const FormatException('Unsupported offline tile-pack journal.');
    }
    final rawManifest = decoded['manifest'];
    final rawTiles = decoded['committedTiles'];
    if (rawManifest is! Map<String, dynamic> || rawTiles is! List) {
      throw const FormatException('Malformed offline tile-pack journal.');
    }
    final manifest = GlobeSqliteOfflineTilePackMetadataStore.decodeManifest(
      jsonEncode(rawManifest),
    );
    if (manifest.packId != expectedPackId) {
      throw const FormatException('Journal key does not match stored pack id.');
    }
    final rawStatus = decoded['status'];
    final status = GlobeOfflineTilePackJournalStatus.values
        .where((candidate) => candidate.name == rawStatus)
        .toList(growable: false);
    if (status.length != 1) {
      throw const FormatException('Unknown offline tile-pack journal status.');
    }
    final committedTiles = rawTiles.map((raw) {
      if (raw is! Map<String, dynamic> ||
          raw['zoom'] is! int ||
          raw['x'] is! int ||
          raw['y'] is! int) {
        throw const FormatException('Malformed journal tile checkpoint.');
      }
      return GlobeTileCoordinate(
        zoom: raw['zoom'] as int,
        x: raw['x'] as int,
        y: raw['y'] as int,
      );
    }).toList(growable: false);
    final updatedAt = decoded['updatedAt'];
    if (updatedAt is! String) {
      throw const FormatException('Invalid journal update timestamp.');
    }
    return GlobeOfflineTilePackJournal(
      manifest: manifest,
      status: status.single,
      committedTiles: committedTiles,
      updatedAt: DateTime.parse(updatedAt),
    );
  }

  @override
  Future<GlobeOfflineTilePackJournal?> readJournal(String packId) async {
    final rows = _database.select(
      'SELECT journal_json FROM globe_offline_tile_pack_journals '
      'WHERE pack_id = ?',
      [packId],
    );
    if (rows.isEmpty) return null;
    return _decodeJournal(
      rows.single['journal_json'] as String,
      expectedPackId: packId,
    );
  }

  @override
  Future<void> writeJournal(GlobeOfflineTilePackJournal journal) async {
    final leaseContext = Zone.current[_leaseZoneKey];
    if (leaseContext is! _GlobeSqlitePackLeaseContext ||
        leaseContext.packId != journal.manifest.packId) {
      await runExclusive(
        journal.manifest.packId,
        () => writeJournal(journal),
      );
      return;
    }
    final encoded = jsonEncode(_encodeJournal(journal));
    payloadStore.runInTransaction((database) {
      _assertLease(database, journal.manifest.packId);
      final rows = database.select(
        'SELECT manifest_json FROM globe_offline_tile_pack_manifests '
        'WHERE pack_id = ?',
        [journal.manifest.packId],
      );
      if (rows.isEmpty) {
        throw StateError(
          'Cannot journal an offline tile pack before its manifest is saved.',
        );
      }
      final persistedManifest =
          GlobeSqliteOfflineTilePackMetadataStore.decodeManifest(
        rows.single['manifest_json'] as String,
      );
      if (!persistedManifest.matches(journal.manifest)) {
        throw StateError(
          'Journal plan does not match the persisted offline tile-pack manifest.',
        );
      }
      database.execute('''
        INSERT INTO globe_offline_tile_pack_journals
          (pack_id, journal_json, updated_at)
        VALUES (?, ?, ?)
        ON CONFLICT(pack_id) DO UPDATE SET
          journal_json = excluded.journal_json,
          updated_at = excluded.updated_at
      ''', [
        journal.manifest.packId,
        encoded,
        journal.updatedAt.toUtc().toIso8601String(),
      ]);
    });
  }

  @override
  Future<void> deletePackAtomically(String packId) async {
    final leaseContext = Zone.current[_leaseZoneKey];
    if (leaseContext is! _GlobeSqlitePackLeaseContext ||
        leaseContext.packId != packId) {
      await runExclusive(packId, () => deletePackAtomically(packId));
      return;
    }
    payloadStore.runInTransaction((database) {
      _assertLease(database, packId);
      database.execute(
        'DELETE FROM globe_offline_tile_pack_journals WHERE pack_id = ?',
        [packId],
      );
      database.execute(
        'DELETE FROM globe_offline_tile_pack_manifests WHERE pack_id = ?',
        [packId],
      );
      _removeOwnerInTransaction(database, _owner(packId));
    });
  }

  @override
  Future<int> removeUnreferencedTiles(
    String packId,
    Set<GlobeTileCoordinate> retainedTiles,
  ) async {
    final leaseContext = Zone.current[_leaseZoneKey];
    if (leaseContext is! _GlobeSqlitePackLeaseContext ||
        leaseContext.packId != packId) {
      return runExclusive(
        packId,
        () => removeUnreferencedTiles(packId, retainedTiles),
      );
    }
    return payloadStore.runInTransaction((database) {
      _assertLease(database, packId);
      final manifest = _manifestInTransaction(database, packId);
      final retained = retainedTiles
          .map((tile) => _payloadKey(manifest.sourceId, tile))
          .toSet();
      final existing = database.select(
        'SELECT payload_key FROM globe_tile_payload_owners WHERE owner_id = ?',
        [_owner(packId)],
      ).map((row) => row['payload_key'] as String).toList(growable: false);
      var removed = 0;
      for (final key in existing) {
        if (retained.contains(key)) continue;
        database.execute(
          'DELETE FROM globe_tile_payload_owners '
          'WHERE owner_id = ? AND payload_key = ?',
          [_owner(packId), key],
        );
        if (database.updatedRows == 1) removed++;
        database.execute('''
          DELETE FROM globe_tile_payloads
          WHERE payload_key = ? AND NOT EXISTS (
            SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
          )
        ''', [key, key]);
      }
      return removed;
    });
  }
}
