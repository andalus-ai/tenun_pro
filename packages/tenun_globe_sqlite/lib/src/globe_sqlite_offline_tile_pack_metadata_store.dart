import 'dart:convert';

import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:tenun_pro/tenun_pro.dart';

import 'globe_sqlite_tile_payload_store.dart';

/// SQLite-backed durable metadata store for offline tile-pack manifests.
///
/// It shares the database and transaction boundary owned by
/// [GlobeSqliteTilePayloadStore]. Tile bytes remain in the shared payload
/// tables; only manifest metadata is serialized here.
class GlobeSqliteOfflineTilePackMetadataStore
    implements GlobeOfflineTilePackMetadataStore {
  GlobeSqliteOfflineTilePackMetadataStore(this.payloadStore);

  final GlobeSqliteTilePayloadStore payloadStore;

  Database get _database => payloadStore.database;

  static Map<String, Object?> encodeManifest(
    GlobeOfflineTilePackManifest manifest,
  ) =>
      <String, Object?>{
        'formatVersion': 1,
        'packId': manifest.packId,
        'sourceId': manifest.sourceId,
        'sourceName': manifest.sourceName,
        'attribution': manifest.attribution,
        'license': manifest.license,
        'scheme': manifest.scheme.name,
        'region': <String, Object?>{
          'west': manifest.region.west,
          'south': manifest.region.south,
          'east': manifest.region.east,
          'north': manifest.region.north,
        },
        'minZoom': manifest.minZoom,
        'maxZoom': manifest.maxZoom,
        'tiles': manifest.tiles
            .map((tile) => <String, Object?>{
                  'zoom': tile.zoom,
                  'x': tile.x,
                  'y': tile.y,
                })
            .toList(growable: false),
        'estimatedBytes': manifest.estimatedBytes,
        'createdAt': manifest.createdAt.toUtc().toIso8601String(),
        // Optional for backward compatibility with manifests written before
        // integrity metadata was serialized.
        'integrity': manifest.integrity
            .map((item) => <String, Object?>{
                  'zoom': item.tile.zoom,
                  'x': item.tile.x,
                  'y': item.tile.y,
                  'algorithm': item.algorithm,
                  'digest': item.digest,
                })
            .toList(growable: false),
      };

  static GlobeOfflineTilePackManifest decodeManifest(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic> || decoded['formatVersion'] != 1) {
      throw const FormatException('Unsupported offline tile-pack manifest.');
    }
    final region = decoded['region'];
    final rawTiles = decoded['tiles'];
    if (region is! Map<String, dynamic> || rawTiles is! List) {
      throw const FormatException('Malformed offline tile-pack manifest.');
    }
    final schemeName = decoded['scheme'];
    GlobeTileScheme? scheme;
    for (final candidate in GlobeTileScheme.values) {
      if (candidate.name == schemeName) {
        scheme = candidate;
        break;
      }
    }
    if (scheme == null) {
      throw FormatException('Unknown tile scheme: $schemeName');
    }
    double number(Object? value, String field) {
      if (value is num && value.isFinite) return value.toDouble();
      throw FormatException('Invalid $field in offline tile-pack manifest.');
    }

    int integer(Object? value, String field) {
      if (value is int) return value;
      throw FormatException('Invalid $field in offline tile-pack manifest.');
    }

    String string(Object? value, String field) {
      if (value is String) return value;
      throw FormatException('Invalid $field in offline tile-pack manifest.');
    }

    GlobeTileCoordinate coordinate(Map<String, dynamic> raw) =>
        GlobeTileCoordinate(
          zoom: integer(raw['zoom'], 'tile.zoom'),
          x: integer(raw['x'], 'tile.x'),
          y: integer(raw['y'], 'tile.y'),
        );

    final tiles = rawTiles.map((raw) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Malformed tile coordinate.');
      }
      return coordinate(raw);
    }).toList(growable: false);

    final rawIntegrity = decoded['integrity'] ?? const <Object?>[];
    if (rawIntegrity is! List) {
      throw const FormatException('Invalid integrity metadata.');
    }
    final integrity = rawIntegrity.map((raw) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Malformed tile integrity entry.');
      }
      return GlobeOfflineTilePackTileIntegrity(
        tile: coordinate(raw),
        algorithm: string(raw['algorithm'], 'integrity.algorithm'),
        digest: string(raw['digest'], 'integrity.digest'),
      );
    }).toList(growable: false);

    final estimated = decoded['estimatedBytes'];
    if (estimated != null && estimated is! int) {
      throw const FormatException('Invalid estimatedBytes.');
    }
    final license = decoded['license'];
    if (license != null && license is! String) {
      throw const FormatException('Invalid license.');
    }
    return GlobeOfflineTilePackManifest(
      packId: string(decoded['packId'], 'packId'),
      sourceId: string(decoded['sourceId'], 'sourceId'),
      sourceName: string(decoded['sourceName'], 'sourceName'),
      attribution: string(decoded['attribution'], 'attribution'),
      license: license as String?,
      scheme: scheme,
      region: GlobeTileRegion(
        west: number(region['west'], 'region.west'),
        south: number(region['south'], 'region.south'),
        east: number(region['east'], 'region.east'),
        north: number(region['north'], 'region.north'),
      ),
      minZoom: integer(decoded['minZoom'], 'minZoom'),
      maxZoom: integer(decoded['maxZoom'], 'maxZoom'),
      tiles: tiles,
      estimatedBytes: estimated as int?,
      createdAt: DateTime.parse(string(decoded['createdAt'], 'createdAt')),
      integrity: integrity,
    );
  }

  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) async {
    final json = jsonEncode(encodeManifest(manifest));
    _database.execute('BEGIN IMMEDIATE');
    try {
      _database.execute('''
        INSERT INTO globe_offline_tile_pack_manifests
          (pack_id, manifest_json, created_at)
        VALUES (?, ?, ?)
        ON CONFLICT(pack_id) DO UPDATE SET
          manifest_json = excluded.manifest_json,
          created_at = excluded.created_at
      ''', [
        manifest.packId,
        json,
        manifest.createdAt.toUtc().toIso8601String(),
      ]);
      _database.execute('COMMIT');
    } catch (_) {
      try {
        _database.execute('ROLLBACK');
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) async {
    final rows = _database.select(
      'SELECT manifest_json FROM globe_offline_tile_pack_manifests '
      'WHERE pack_id = ?',
      [packId],
    );
    if (rows.isEmpty) return null;
    final manifest = decodeManifest(rows.single['manifest_json'] as String);
    if (manifest.packId != packId) {
      throw const FormatException('Manifest key does not match stored pack id.');
    }
    return manifest;
  }

  @override
  Future<List<GlobeOfflineTilePackManifest>> listManifests() async {
    final rows = _database.select(
      'SELECT pack_id, manifest_json FROM globe_offline_tile_pack_manifests '
      'ORDER BY created_at, pack_id',
    );
    return rows.map((row) {
      final manifest = decodeManifest(row['manifest_json'] as String);
      if (manifest.packId != row['pack_id']) {
        throw const FormatException(
          'Manifest key does not match stored pack id.',
        );
      }
      return manifest;
    }).toList(growable: false);
  }

  @override
  Future<void> deletePackMetadata(String packId) async {
    _database.execute(
      'DELETE FROM globe_offline_tile_pack_manifests WHERE pack_id = ?',
      [packId],
    );
  }
}
