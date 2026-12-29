import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

class _ByteSumDigest implements GlobeSharedTilePayloadDigest {
  @override
  String get algorithm => 'test-byte-sum';

  @override
  String digest(Uint8List bytes) =>
      bytes.fold<int>(0, (sum, byte) => sum + byte).toString();
}

void main() {
  group('SQLite adapter integration', () {
    late GlobeSqliteTilePayloadStore store;

    setUp(() {
      store = GlobeSqliteTilePayloadStore(
        sqlite3.openInMemory(),
      );
    });

    tearDown(() => store.close());

    test('implements the persistent tile cache store contract', () async {
      final cache = GlobeSharedPayloadTileCacheStore(payloads: store);
      final key = 'tenant-a/provider-a/2/1/1';
      final bytes = Uint8List.fromList([10, 20, 30]);
      await cache.writeAtomically(GlobePersistentTileCacheEntry(
        key: key,
        bytes: bytes,
        schemaVersion: 1,
        createdAt: DateTime.utc(2026, 12, 30),
      ));

      final entry = await cache.read(key);
      expect(entry!.bytes, bytes);
      expect(entry.schemaVersion, 1);
      expect(await store.listAllPayloadKeys(), ['provider-a/2/1/1']);
    });

    test('audit reports unique physical bytes and per-owner reference bytes',
        () async {
      final bytes = Uint8List.fromList([2, 3, 5]);
      for (final owner in ['cache:a', 'offline-pack:b']) {
        await store.writeReference(GlobeSharedTilePayloadReference(
          ownerId: owner,
          payloadKey: 'provider-a/4/3/2',
          bytes: bytes,
        ));
      }

      final report = await GlobeSharedTilePayloadMaintenance(
        store: store,
        digest: _ByteSumDigest(),
      ).audit();

      expect(report.payloadCount, 1);
      expect(report.ownerReferenceCount, 2);
      expect(report.uniquePayloadBytes, 3);
      expect(report.referencedBytes, 6);
      expect(report.inconsistentEntries, isEmpty);
      expect(report.entries.single.digest, '10');
    });

    test('owner removal does not implicitly collect unrelated orphans',
        () async {
      store.database.execute('''
        INSERT INTO globe_tile_payloads(payload_key, payload, byte_length)
        VALUES ('preexisting-orphan', ?, 1)
      ''', [Uint8List.fromList([99])]);
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'owner:remove',
        payloadKey: 'owned-payload',
        bytes: Uint8List.fromList([1]),
      ));

      expect(await store.removeOwner('owner:remove'), 1);
      expect(await store.readPayload('owned-payload'), isNull);
      expect(await store.readPayload('preexisting-orphan'),
          Uint8List.fromList([99]));
    });
  });
}
