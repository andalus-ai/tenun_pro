import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

void main() {
  group('GlobeSqliteOfflineTilePackMetadataStore', () {
    late Directory directory;
    late String databasePath;
    late GlobeSqliteTilePayloadStore payloads;
    late GlobeSqliteOfflineTilePackMetadataStore metadata;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('tenun-globe-packs-');
      databasePath = '${directory.path}/tiles.sqlite';
      payloads = GlobeSqliteTilePayloadStore.open(databasePath);
      metadata = GlobeSqliteOfflineTilePackMetadataStore(payloads);
    });

    tearDown(() {
      payloads.close();
      directory.deleteSync(recursive: true);
    });

    GlobeOfflineTilePackManifest manifest({
      String id = 'city-pack',
      GlobeTileScheme scheme = GlobeTileScheme.tms,
    }) =>
        GlobeOfflineTilePackManifest(
          packId: id,
          sourceId: 'provider-a',
          sourceName: 'Provider A',
          attribution: '© Provider A',
          license: 'Provider license',
          scheme: scheme,
          region: const GlobeTileRegion(
            west: 100,
            south: -8,
            east: 110,
            north: -5,
          ),
          minZoom: 2,
          maxZoom: 3,
          tiles: const [
            GlobeTileCoordinate(zoom: 2, x: 3, y: 2),
            GlobeTileCoordinate(zoom: 3, x: 6, y: 4),
          ],
          integrity: const [
            GlobeOfflineTilePackTileIntegrity(
              tile: GlobeTileCoordinate(zoom: 2, x: 3, y: 2),
              algorithm: 'sha256',
              digest: '0123456789abcdef',
            ),
          ],
          estimatedBytes: 8192,
          createdAt: DateTime.utc(2026, 12, 30, 1, 2, 3),
        );

    test('round-trips complete manifest metadata and canonical tiles', () async {
      final original = manifest();
      await metadata.saveManifest(original);

      final restored = await metadata.readManifest(original.packId);

      expect(restored, isNotNull);
      expect(restored!.packId, original.packId);
      expect(restored.sourceId, original.sourceId);
      expect(restored.sourceName, original.sourceName);
      expect(restored.attribution, original.attribution);
      expect(restored.license, original.license);
      expect(restored.scheme, GlobeTileScheme.tms);
      expect(restored.region.west, 100);
      expect(restored.region.south, -8);
      expect(restored.region.east, 110);
      expect(restored.region.north, -5);
      expect(restored.minZoom, 2);
      expect(restored.maxZoom, 3);
      expect(restored.tiles, original.tiles);
      expect(restored.integrity, hasLength(1));
      expect(restored.integrity.single.tile, original.integrity.single.tile);
      expect(restored.integrity.single.algorithm, 'sha256');
      expect(restored.integrity.single.digest, '0123456789abcdef');
      expect(restored.estimatedBytes, 8192);
      expect(restored.createdAt, original.createdAt);
    });

    test('reads legacy manifests without integrity metadata', () async {
      payloads.database.execute('''
        INSERT INTO globe_offline_tile_pack_manifests
          (pack_id, manifest_json, created_at)
        VALUES (?, ?, ?)
      ''', [
        'legacy-pack',
        '{"formatVersion":1,"packId":"legacy-pack","sourceId":"provider-a",'
            '"sourceName":"Provider A","attribution":"Provider attribution",'
            '"license":null,"scheme":"xyz","region":{"west":0,"south":0,'
            '"east":1,"north":1},"minZoom":0,"maxZoom":0,"tiles":[],'
            '"estimatedBytes":null,"createdAt":"2026-12-30T00:00:00.000Z"}',
        '2026-12-30T00:00:00.000Z',
      ]);

      final restored = await metadata.readManifest('legacy-pack');
      expect(restored, isNotNull);
      expect(restored!.integrity, isEmpty);
    });

    test('upsert replaces a manifest and list order is deterministic', () async {
      await metadata.saveManifest(manifest(id: 'z-pack'));
      await metadata.saveManifest(manifest(id: 'a-pack'));
      await metadata.saveManifest(manifest(
        id: 'z-pack',
        scheme: GlobeTileScheme.xyz,
      ));

      final all = await metadata.listManifests();

      expect(all.map((item) => item.packId), ['a-pack', 'z-pack']);
      expect(all.last.scheme, GlobeTileScheme.xyz);
      expect(all.last.createdAt, manifest(id: 'z-pack').createdAt);
      expect(all.last.integrity, hasLength(1));
    });

    test('metadata survives closing and reopening the database', () async {
      final original = manifest();
      await metadata.saveManifest(original);
      payloads.close();

      payloads = GlobeSqliteTilePayloadStore.open(databasePath);
      metadata = GlobeSqliteOfflineTilePackMetadataStore(payloads);

      final restored = await metadata.readManifest(original.packId);
      expect(restored, isNotNull);
      expect(restored!.tiles, original.tiles);
      expect(restored.integrity.map((item) => item.digest), ['0123456789abcdef']);
    });

    test('deleting metadata is idempotent and leaves payload ownership alone',
        () async {
      final original = manifest();
      await metadata.saveManifest(original);
      await payloads.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'offline-pack:${original.packId}',
        payloadKey: 'provider-a/2/3/2',
        bytes: Uint8List.fromList([1, 2, 3]),
      ));

      await metadata.deletePackMetadata(original.packId);
      await metadata.deletePackMetadata(original.packId);

      expect(await metadata.readManifest(original.packId), isNull);
      expect(await payloads.listPayloadKeys('offline-pack:${original.packId}'),
          ['provider-a/2/3/2']);
    });

    test('shared offline-pack adapter restores manifest and tile after reopen',
        () async {
      final original = manifest();
      const coordinate = GlobeTileCoordinate(zoom: 2, x: 3, y: 2);
      final bytes = Uint8List.fromList([7, 8, 9, 10]);
      final packs = GlobeSharedPayloadOfflineTilePackStore(
        metadata: metadata,
        payloads: payloads,
      );
      await packs.saveManifest(original);
      await packs.writeTile('city-pack', coordinate, bytes);
      payloads.close();

      payloads = GlobeSqliteTilePayloadStore.open(databasePath);
      metadata = GlobeSqliteOfflineTilePackMetadataStore(payloads);
      final restoredPacks = GlobeSharedPayloadOfflineTilePackStore(
        metadata: metadata,
        payloads: payloads,
      );

      final restored = await restoredPacks.readManifest('city-pack');
      expect(restored, isNotNull);
      expect(restored!.integrity.map((item) => item.digest), ['0123456789abcdef']);
      expect(await restoredPacks.readTile('city-pack', coordinate), bytes);
      await restoredPacks.deletePack('city-pack');
      expect(await restoredPacks.readManifest('city-pack'), isNull);
      expect(await payloads.listPayloadKeys('offline-pack:city-pack'), isEmpty);
    });

    test('migrates to schema version 2 and rejects unsupported future versions',
        () async {
      expect(
        payloads.database.select('PRAGMA user_version').single['user_version'],
        2,
      );
      payloads.close();
      final futureDatabase = sqlite3.open(databasePath);
      futureDatabase.execute('PRAGMA user_version = 3');
      futureDatabase.close();
      expect(
        () => GlobeSqliteTilePayloadStore.open(databasePath),
        throwsStateError,
      );
    });
  });
}
