import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:tenun_pro/tenun_pro.dart';

import 'globe_sqlite_offline_tile_pack_metadata_store.dart';
import 'globe_sqlite_tile_payload_store.dart';

/// SQLite offline-pack adapter with pack-level atomic lifecycle operations.
///
/// Manifest replacement and stale-reference cleanup share one SQLite
/// transaction. Pack deletion removes manifest metadata and owner references
/// in one transaction. Tile writes are individually atomic and validate the
/// current manifest inside the same transaction as the payload/reference write.
class GlobeSqliteOfflineTilePackStore
    implements
        GlobeOfflineTilePackCatalog,
        GlobeOfflineTilePackAtomicWriter,
        GlobeOfflineTilePackOperationCoordinator,
        GlobeOfflineTilePackTileReconciler,
        GlobeTransactionalOfflineTilePackStore {
  GlobeSqliteOfflineTilePackStore(this.payloadStore)
      : metadataStore = GlobeSqliteOfflineTilePackMetadataStore(payloadStore);

  final GlobeSqliteTilePayloadStore payloadStore;
  final GlobeSqliteOfflineTilePackMetadataStore metadataStore;

  final Map<String, Future<void>> _tails = {};

  Database get _database => payloadStore.database;

  String _owner(String packId) => 'offline-pack:$packId';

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
  Future<T> runExclusive<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    if (packId.trim().isEmpty) {
      throw ArgumentError.value(packId, 'packId', 'Must not be empty.');
    }
    final previous = _tails[packId] ?? Future<void>.value();
    final gate = Completer<void>();
    _tails[packId] = gate.future;
    await previous;
    try {
      return await operation();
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
    final json = GlobeSqliteOfflineTilePackMetadataStore.encodeManifest(
      manifest,
    );
    final encoded = jsonEncodeManifest(json);
    final owner = _owner(manifest.packId);
    final retainedKeys = manifest.tiles
        .map((tile) => _payloadKey(manifest.sourceId, tile))
        .toSet();
    payloadStore.runInTransaction((database) {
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
    payloadStore.runInTransaction((database) {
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

  @override
  Future<void> deletePackAtomically(String packId) async {
    payloadStore.runInTransaction((database) {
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
  ) async =>
      payloadStore.runInTransaction((database) {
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

String jsonEncodeManifest(Map<String, Object?> value) => jsonEncode(value);
