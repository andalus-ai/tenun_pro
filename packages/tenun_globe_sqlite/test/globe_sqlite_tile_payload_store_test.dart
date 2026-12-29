import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

void main() {
  group('GlobeSqliteTilePayloadStore', () {
    late Directory directory;
    late String databasePath;
    late GlobeSqliteTilePayloadStore store;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('tenun-globe-sqlite-');
      databasePath = '${directory.path}/tiles.sqlite';
      store = GlobeSqliteTilePayloadStore.open(databasePath);
    });

    tearDown(() {
      store.close();
      directory.deleteSync(recursive: true);
    });

    test('deduplicates bytes across owners and preserves owner metadata', () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      const provenance = GlobeTileProvenance(
        sourceId: 'provider-a', sourceName: 'Provider A',
        attribution: '© Provider A', license: 'ODbL',
      );
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:a', payloadKey: 'provider-a/2/1/1',
        bytes: bytes, schemaVersion: 1,
        createdAt: DateTime.utc(2026, 1, 2), provenance: provenance,
      ));
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'pack:b', payloadKey: 'provider-a/2/1/1', bytes: bytes,
      ));
      expect(await store.listAllPayloadKeys(), ['provider-a/2/1/1']);
      expect(await store.listOwnersForPayload('provider-a/2/1/1'),
          ['cache:a', 'pack:b']);
      final cached = await store.readReference('cache:a', 'provider-a/2/1/1');
      expect(cached!.schemaVersion, 1);
      expect(cached.provenance!.sourceId, 'provider-a');
      expect(cached.bytes, bytes);
    });

    test('rejects payload-key collision without adding an owner', () async {
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'owner:a', payloadKey: 'same-key',
        bytes: Uint8List.fromList([1, 2]),
      ));
      await expectLater(
        store.writeReference(GlobeSharedTilePayloadReference(
          ownerId: 'owner:b', payloadKey: 'same-key',
          bytes: Uint8List.fromList([9, 9]),
        )),
        throwsA(isA<StateError>()),
      );
      expect(await store.listAllOwners(), ['owner:a']);
      expect(await store.readPayload('same-key'), Uint8List.fromList([1, 2]));
    });

    test('updates reference metadata without duplicating ownership', () async {
      const key = 'source/1/0/0';
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:x', payloadKey: key,
        bytes: Uint8List.fromList([7]), schemaVersion: 1,
      ));
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:x', payloadKey: key,
        bytes: Uint8List.fromList([7]), schemaVersion: 2,
      ));
      expect((await store.readReference('cache:x', key))!.schemaVersion, 2);
      expect(await store.listOwnersForPayload(key), ['cache:x']);
    });

    test('reclaims bytes only after the final owner is removed', () async {
      const key = 'source/1/0/0';
      for (final owner in ['cache:x', 'pack:y']) {
        await store.writeReference(GlobeSharedTilePayloadReference(
          ownerId: owner, payloadKey: key,
          bytes: Uint8List.fromList([1, 2, 3]),
        ));
      }
      expect(await store.removeReference('cache:x', key), isTrue);
      expect(await store.readPayload(key), isNotNull);
      expect(await store.removeOwner('pack:y'), 1);
      expect(await store.readPayload(key), isNull);
    });

    test('garbage collection is dry-run by default and bounded', () async {
      for (final key in ['orphan:a', 'orphan:b', 'orphan:c']) {
        await store.writeReference(GlobeSharedTilePayloadReference(
          ownerId: 'temporary:$key', payloadKey: key,
          bytes: Uint8List.fromList([1, 2]),
        ));
        await store.removeOwner('temporary:$key');
      }
      final preview = await store.collectUnreferencedPayloads();
      expect(preview.candidates, 3);
      expect(preview.removed, 0);
      expect(await store.listAllPayloadKeys(), hasLength(3));
      final applied = await store.collectUnreferencedPayloads(
        dryRun: false, maxPayloads: 2,
      );
      expect(applied.removed, 2);
      expect(applied.bytesRemoved, 4);
      expect(await store.listAllPayloadKeys(), hasLength(1));
    });

    test('reopens durable database with references intact', () async {
      const key = 'provider/3/2/1';
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'offline-pack:one', payloadKey: key,
        bytes: Uint8List.fromList([4, 5, 6]), schemaVersion: 3,
      ));
      store.close();
      store = GlobeSqliteTilePayloadStore.open(databasePath);
      final reopened = await store.readReference('offline-pack:one', key);
      expect(reopened!.bytes, Uint8List.fromList([4, 5, 6]));
      expect(reopened.schemaVersion, 3);
    });

    test('prefix matching treats wildcard characters literally', () async {
      for (final owner in ['cache:a_%', 'cache:a_x', 'other']) {
        await store.writeReference(GlobeSharedTilePayloadReference(
          ownerId: owner, payloadKey: 'payload:$owner',
          bytes: Uint8List.fromList([1]),
        ));
      }
      expect(await store.listOwners('cache:a_%'), ['cache:a_%']);
    });
  });
}
