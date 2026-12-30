import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

void main() {
  group('GlobeSqliteOfflineTilePackStore', () {
    late Directory directory;
    late GlobeSqliteTilePayloadStore payloads;
    late GlobeSqliteOfflineTilePackStore packs;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('tenun-atomic-packs-');
      payloads = GlobeSqliteTilePayloadStore.open(
        '${directory.path}/tiles.sqlite',
      );
      packs = GlobeSqliteOfflineTilePackStore(payloads);
    });

    tearDown(() {
      payloads.close();
      directory.deleteSync(recursive: true);
    });

    GlobeOfflineTilePackManifest manifest({
      String sourceId = 'source-a',
      Iterable<GlobeTileCoordinate> tiles = const [
        GlobeTileCoordinate(zoom: 2, x: 1, y: 1),
      ],
      DateTime? createdAt,
    }) =>
        GlobeOfflineTilePackManifest(
          packId: 'pack-a',
          sourceId: sourceId,
          sourceName: sourceId,
          attribution: 'Attribution',
          region: const GlobeTileRegion(
            west: 10,
            south: -5,
            east: 15,
            north: 0,
          ),
          minZoom: 2,
          maxZoom: 2,
          tiles: tiles,
          createdAt: createdAt ?? DateTime.utc(2026, 12, 30),
        );

    const firstTile = GlobeTileCoordinate(zoom: 2, x: 1, y: 1);
    const secondTile = GlobeTileCoordinate(zoom: 2, x: 2, y: 1);

    test('manifest replacement and stale-reference cleanup are atomic',
        () async {
      await packs.saveManifest(manifest());
      await packs.writeTile('pack-a', firstTile, Uint8List.fromList([1, 2]));
      await packs.saveManifest(manifest(
        sourceId: 'source-b',
        tiles: [secondTile],
        createdAt: DateTime.utc(2026, 12, 31),
      ));

      final restored = await packs.readManifest('pack-a');
      expect(restored!.sourceId, 'source-b');
      expect(restored.tiles, [secondTile]);
      expect(await payloads.listPayloadKeys('offline-pack:pack-a'), isEmpty);
      expect(
        await packs.readTile('pack-a', firstTile),
        isNull,
      );
    });

    test('replacement rolls back manifest and references together on failure',
        () async {
      await packs.saveManifest(manifest());
      await packs.writeTile('pack-a', firstTile, Uint8List.fromList([1, 2]));
      payloads.database.execute('''
        CREATE TRIGGER reject_pack_owner_delete
        BEFORE DELETE ON globe_tile_payload_owners
        WHEN OLD.owner_id = 'offline-pack:pack-a'
        BEGIN SELECT RAISE(ABORT, 'injected failure'); END
      ''');

      await expectLater(
        packs.saveManifest(manifest(
          sourceId: 'source-b',
          tiles: [secondTile],
        )),
        throwsA(anything),
      );

      final restored = await packs.readManifest('pack-a');
      expect(restored!.sourceId, 'source-a');
      expect(restored.tiles, [firstTile]);
      expect(
        await packs.readTile('pack-a', firstTile),
        [1, 2],
      );
    });

    test('deletion removes manifest and owner references atomically', () async {
      await packs.saveManifest(manifest());
      await packs.writeTile('pack-a', firstTile, Uint8List.fromList([3, 4]));
      await packs.deletePack('pack-a');

      expect(await packs.readManifest('pack-a'), isNull);
      expect(await payloads.listPayloadKeys('offline-pack:pack-a'), isEmpty);
      expect(await payloads.listAllPayloadKeys(), isEmpty);
    });

    test('deletion rolls back metadata when owner cleanup fails', () async {
      await packs.saveManifest(manifest());
      await packs.writeTile('pack-a', firstTile, Uint8List.fromList([3, 4]));
      payloads.database.execute('''
        CREATE TRIGGER reject_pack_owner_delete
        BEFORE DELETE ON globe_tile_payload_owners
        WHEN OLD.owner_id = 'offline-pack:pack-a'
        BEGIN SELECT RAISE(ABORT, 'injected failure'); END
      ''');

      await expectLater(packs.deletePack('pack-a'), throwsA(anything));

      expect(await packs.readManifest('pack-a'), isNotNull);
      expect(await packs.readTile('pack-a', firstTile), [3, 4]);
    });

    test('retains shared payload while another owner still references it',
        () async {
      await packs.saveManifest(manifest());
      final bytes = Uint8List.fromList([8, 9, 10]);
      await packs.writeTile('pack-a', firstTile, bytes);
      await payloads.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'tile-cache-entry:namespace/source-a/2/1/1',
        payloadKey: 'source-a/2/1/1',
        bytes: bytes,
      ));

      await packs.deletePack('pack-a');

      expect(await payloads.readPayload('source-a/2/1/1'), bytes);
      expect(
        await payloads.listOwnersForPayload('source-a/2/1/1'),
        ['tile-cache-entry:namespace/source-a/2/1/1'],
      );
    });
  });
}
