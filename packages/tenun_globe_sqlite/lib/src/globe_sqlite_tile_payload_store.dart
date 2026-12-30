import 'dart:typed_data';
import 'package:sqlite3/sqlite3.dart';
import 'package:tenun_pro/tenun_pro.dart';

/// SQLite-backed transactional implementation of Tenun's shared globe payload
/// store and maintenance capability. The adapter owns no database when
/// constructed with [database]; use [open] to own a durable database file.
///
/// SQLite serializes writers across database connections. WAL and FULL
/// synchronous durability are enabled by default. Calls are synchronous
/// internally; UI workloads should use a database worker isolate.
class GlobeSqliteTilePayloadStore
    implements GlobeSharedTilePayloadMaintenanceStore {
  GlobeSqliteTilePayloadStore(this.database, {bool configureDatabase = true})
      : _ownsDatabase = false {
    _initialize(configureDatabase: configureDatabase);
  }

  GlobeSqliteTilePayloadStore._owned(this.database) : _ownsDatabase = true {
    _initialize(configureDatabase: true);
  }

  factory GlobeSqliteTilePayloadStore.open(String path,
      {int busyTimeoutMilliseconds = 5000}) {
    if (path.trim().isEmpty) {
      throw ArgumentError.value(path, 'path', 'Must not be empty.');
    }
    if (busyTimeoutMilliseconds < 0) {
      throw ArgumentError.value(busyTimeoutMilliseconds,
          'busyTimeoutMilliseconds', 'Must not be negative.');
    }
    final db = sqlite3.open(path);
    try {
      db.execute('PRAGMA busy_timeout = $busyTimeoutMilliseconds');
      return GlobeSqliteTilePayloadStore._owned(db);
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  final Database database;
  final bool _ownsDatabase;
  bool _closed = false;
  static const int schemaVersion = 4;

  void _initialize({required bool configureDatabase}) {
    if (configureDatabase) {
      database.execute('PRAGMA foreign_keys = ON');
      database.execute('PRAGMA journal_mode = WAL');
      database.execute('PRAGMA synchronous = FULL');
    }
    final version =
        database.select('PRAGMA user_version').single['user_version'] as int;
    if (version > schemaVersion) {
      throw StateError('Database schema $version is newer than supported '
          'schema $schemaVersion.');
    }
    if (version == 0) {
      _transaction(() {
        database.execute('''
          CREATE TABLE IF NOT EXISTS globe_tile_payloads (
            payload_key TEXT NOT NULL PRIMARY KEY,
            payload BLOB NOT NULL,
            byte_length INTEGER NOT NULL CHECK (byte_length >= 0)
          ) STRICT
        ''');
        database.execute('''
          CREATE TABLE IF NOT EXISTS globe_tile_payload_owners (
            owner_id TEXT NOT NULL,
            payload_key TEXT NOT NULL,
            schema_version INTEGER,
            created_at TEXT,
            provenance_source_id TEXT,
            provenance_source_name TEXT,
            provenance_attribution TEXT,
            provenance_license TEXT,
            PRIMARY KEY (owner_id, payload_key),
            FOREIGN KEY (payload_key)
              REFERENCES globe_tile_payloads(payload_key) ON DELETE CASCADE
          ) STRICT
        ''');
        database.execute('''
          CREATE INDEX IF NOT EXISTS idx_globe_payload_owners_by_payload
          ON globe_tile_payload_owners(payload_key, owner_id)
        ''');
        database.execute('''
          CREATE INDEX IF NOT EXISTS idx_globe_payload_owners_by_owner
          ON globe_tile_payload_owners(owner_id, payload_key)
        ''');
      });
    }
    if (version < 2) {
      _transaction(() {
        database.execute('''
          CREATE TABLE IF NOT EXISTS globe_offline_tile_pack_manifests (
            pack_id TEXT NOT NULL PRIMARY KEY,
            manifest_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          ) STRICT
        ''');
        database.execute('''
          CREATE INDEX IF NOT EXISTS idx_globe_pack_manifests_created
          ON globe_offline_tile_pack_manifests(created_at, pack_id)
        ''');
        database.execute('PRAGMA user_version = 2');
      });
    }
    if (version < 3) {
      _transaction(() {
        database.execute('''
          CREATE TABLE IF NOT EXISTS globe_offline_tile_pack_journals (
            pack_id TEXT NOT NULL PRIMARY KEY
              REFERENCES globe_offline_tile_pack_manifests(pack_id)
              ON DELETE CASCADE,
            journal_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
          ) STRICT
        ''');
        database.execute('''
          CREATE INDEX IF NOT EXISTS idx_globe_pack_journals_updated
          ON globe_offline_tile_pack_journals(updated_at, pack_id)
        ''');
        database.execute('PRAGMA user_version = 3');
      });
    }
    if (version < 4) {
      _transaction(() {
        database.execute('''
          CREATE TABLE IF NOT EXISTS globe_offline_tile_pack_leases (
            pack_id TEXT NOT NULL PRIMARY KEY
              REFERENCES globe_offline_tile_pack_manifests(pack_id)
              ON DELETE CASCADE,
            lease_token TEXT,
            fencing_token INTEGER NOT NULL DEFAULT 0 CHECK (fencing_token >= 0),
            expires_at_ms INTEGER NOT NULL DEFAULT 0,
            updated_at_ms INTEGER NOT NULL
          ) STRICT
        ''');
        database.execute('''
          CREATE INDEX IF NOT EXISTS idx_globe_pack_leases_expiry
          ON globe_offline_tile_pack_leases(expires_at_ms, pack_id)
        ''');
        database.execute('PRAGMA user_version = $schemaVersion');
      });
    }
  }

  void _ensureOpen() {
    if (_closed) throw StateError('SQLite tile payload store is closed.');
  }

  T _transaction<T>(T Function() operation) {
    _ensureOpen();
    database.execute('BEGIN IMMEDIATE');
    try {
      final result = operation();
      database.execute('COMMIT');
      return result;
    } catch (_) {
      try {
        database.execute('ROLLBACK');
      } catch (_) {
        // Preserve the original error if SQLite already rolled back.
      }
      rethrow;
    }
  }

  /// Runs a synchronous operation inside the adapter's SQLite write transaction.
  ///
  /// Exposed for sibling adapter components that must atomically update
  /// multiple tables in this database. Do not perform asynchronous work inside
  /// [operation]; the SQLite transaction is held until it returns.
  T runInTransaction<T>(T Function(Database database) operation) =>
      _transaction(() => operation(database));

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Uint8List _blob(Object? value) {
    if (value is Uint8List) return Uint8List.fromList(value);
    if (value is List<int>) return Uint8List.fromList(value);
    throw StateError('SQLite payload column did not contain a BLOB.');
  }

  @override
  Future<void> writeReference(GlobeSharedTilePayloadReference reference) async {
    _ensureOpen();
    _transaction(() {
      final rows = database.select(
        'SELECT payload FROM globe_tile_payloads WHERE payload_key = ?',
        [reference.payloadKey],
      );
      if (rows.isEmpty) {
        database.execute(
          'INSERT INTO globe_tile_payloads(payload_key, payload, byte_length) '
          'VALUES (?, ?, ?)',
          [reference.payloadKey, reference.bytes, reference.bytes.length],
        );
      } else if (!_sameBytes(_blob(rows.single['payload']), reference.bytes)) {
        throw StateError(
          'Payload key collision for "${reference.payloadKey}": '
          'the key already identifies different bytes.',
        );
      }
      final p = reference.provenance;
      database.execute('''
        INSERT INTO globe_tile_payload_owners (
          owner_id, payload_key, schema_version, created_at,
          provenance_source_id, provenance_source_name,
          provenance_attribution, provenance_license
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(owner_id, payload_key) DO UPDATE SET
          schema_version = excluded.schema_version,
          created_at = excluded.created_at,
          provenance_source_id = excluded.provenance_source_id,
          provenance_source_name = excluded.provenance_source_name,
          provenance_attribution = excluded.provenance_attribution,
          provenance_license = excluded.provenance_license
      ''', [
        reference.ownerId,
        reference.payloadKey,
        reference.schemaVersion,
        reference.createdAt?.toUtc().toIso8601String(),
        p?.sourceId,
        p?.sourceName,
        p?.attribution,
        p?.license,
      ]);
    });
  }

  @override
  Future<GlobeSharedTilePayloadReference?> readReference(
      String ownerId, String payloadKey) async {
    _ensureOpen();
    final rows = database.select('''
      SELECT p.payload, r.schema_version, r.created_at,
             r.provenance_source_id, r.provenance_source_name,
             r.provenance_attribution, r.provenance_license
      FROM globe_tile_payload_owners r
      INNER JOIN globe_tile_payloads p ON p.payload_key = r.payload_key
      WHERE r.owner_id = ? AND r.payload_key = ?
    ''', [ownerId, payloadKey]);
    if (rows.isEmpty) return null;
    final row = rows.single;
    final sourceId = row['provenance_source_id'] as String?;
    final provenance = sourceId == null
        ? null
        : GlobeTileProvenance(
            sourceId: sourceId,
            sourceName: row['provenance_source_name'] as String,
            attribution: row['provenance_attribution'] as String,
            license: row['provenance_license'] as String?,
          );
    final createdAt = row['created_at'] as String?;
    return GlobeSharedTilePayloadReference(
      ownerId: ownerId,
      payloadKey: payloadKey,
      bytes: _blob(row['payload']),
      schemaVersion: row['schema_version'] as int?,
      createdAt: createdAt == null ? null : DateTime.parse(createdAt),
      provenance: provenance,
    );
  }

  @override
  Future<bool> removeReference(String ownerId, String payloadKey) async {
    _ensureOpen();
    return _transaction(() {
      database.execute(
        'DELETE FROM globe_tile_payload_owners WHERE owner_id = ? '
        'AND payload_key = ?',
        [ownerId, payloadKey],
      );
      final removed = database.updatedRows > 0;
      database.execute('''
        DELETE FROM globe_tile_payloads
        WHERE payload_key = ? AND NOT EXISTS (
          SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
        )
      ''', [payloadKey, payloadKey]);
      return removed;
    });
  }

  @override
  Future<List<String>> listPayloadKeys(String ownerId) async {
    _ensureOpen();
    return database.select(
      'SELECT payload_key FROM globe_tile_payload_owners '
      'WHERE owner_id = ? ORDER BY payload_key',
      [ownerId],
    ).map((r) => r['payload_key'] as String).toList();
  }

  @override
  Future<int> removeOwner(String ownerId) async {
    _ensureOpen();
    return _transaction(() {
      final ownedKeys = database.select(
        'SELECT payload_key FROM globe_tile_payload_owners WHERE owner_id = ?',
        [ownerId],
      ).map((row) => row['payload_key'] as String).toList();
      database.execute(
        'DELETE FROM globe_tile_payload_owners WHERE owner_id = ?', [ownerId]);
      final count = database.updatedRows;
      for (final key in ownedKeys) {
        database.execute('''
          DELETE FROM globe_tile_payloads
          WHERE payload_key = ? AND NOT EXISTS (
            SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
          )
        ''', [key, key]);
      }
      return count;
    });
  }

  @override
  Future<List<String>> listOwners(String ownerPrefix) async {
    _ensureOpen();
    return database.select('''
      SELECT DISTINCT owner_id FROM globe_tile_payload_owners
      WHERE substr(owner_id, 1, ?) = ? ORDER BY owner_id
    ''', [ownerPrefix.length, ownerPrefix])
        .map((r) => r['owner_id'] as String).toList();
  }

  @override
  Future<List<String>> listAllPayloadKeys() async {
    _ensureOpen();
    return database.select(
      'SELECT payload_key FROM globe_tile_payloads ORDER BY payload_key',
    ).map((r) => r['payload_key'] as String).toList();
  }

  @override
  Future<List<String>> listAllOwners() async {
    _ensureOpen();
    return database.select(
      'SELECT DISTINCT owner_id FROM globe_tile_payload_owners ORDER BY owner_id',
    ).map((r) => r['owner_id'] as String).toList();
  }

  @override
  Future<List<String>> listOwnersForPayload(String payloadKey) async {
    _ensureOpen();
    return database.select(
      'SELECT owner_id FROM globe_tile_payload_owners '
      'WHERE payload_key = ? ORDER BY owner_id',
      [payloadKey],
    ).map((r) => r['owner_id'] as String).toList();
  }

  @override
  Future<Uint8List?> readPayload(String payloadKey) async {
    _ensureOpen();
    final rows = database.select(
      'SELECT payload FROM globe_tile_payloads WHERE payload_key = ?',
      [payloadKey],
    );
    return rows.isEmpty ? null : _blob(rows.single['payload']);
  }

  @override
  Future<GlobeSharedTilePayloadGarbageCollectionResult>
      collectUnreferencedPayloads({bool dryRun = true, int? maxPayloads}) async {
    _ensureOpen();
    if (maxPayloads != null && maxPayloads <= 0) {
      throw ArgumentError.value(maxPayloads, 'maxPayloads', 'Must be positive.');
    }
    return _transaction(() {
      final limit = maxPayloads == null ? '' : ' LIMIT $maxPayloads';
      final candidates = database.select('''
        SELECT payload_key, byte_length FROM globe_tile_payloads p
        WHERE NOT EXISTS (
          SELECT 1 FROM globe_tile_payload_owners r
          WHERE r.payload_key = p.payload_key
        )
        ORDER BY payload_key$limit
      ''');
      if (dryRun) {
        return GlobeSharedTilePayloadGarbageCollectionResult(
          candidates: candidates.length, removed: 0, bytesRemoved: 0,
          dryRun: true,
        );
      }
      var removed = 0;
      var bytesRemoved = 0;
      for (final candidate in candidates) {
        final key = candidate['payload_key'] as String;
        final length = candidate['byte_length'] as int;
        database.execute('''
          DELETE FROM globe_tile_payloads
          WHERE payload_key = ? AND NOT EXISTS (
            SELECT 1 FROM globe_tile_payload_owners WHERE payload_key = ?
          )
        ''', [key, key]);
        if (database.updatedRows == 1) {
          removed++;
          bytesRemoved += length;
        }
      }
      return GlobeSharedTilePayloadGarbageCollectionResult(
        candidates: candidates.length, removed: removed,
        bytesRemoved: bytesRemoved, dryRun: false,
      );
    });
  }

  /// Closes the database only when this adapter opened it via [open].
  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsDatabase) database.close();
  }
}
