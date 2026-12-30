import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

void main() {
  group('GlobeSqliteOfflineTilePackStore durable leases', () {
    late Directory directory;
    late String databasePath;
    late GlobeSqliteTilePayloadStore payloadsA;
    late GlobeSqliteTilePayloadStore payloadsB;
    late GlobeSqliteOfflineTilePackStore packsA;
    late GlobeSqliteOfflineTilePackStore packsB;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('tenun-pack-leases-');
      databasePath = '${directory.path}/tiles.sqlite';
      payloadsA = GlobeSqliteTilePayloadStore.open(databasePath);
      payloadsB = GlobeSqliteTilePayloadStore.open(databasePath);
      packsA = GlobeSqliteOfflineTilePackStore(
        payloadsA,
        leaseDuration: const Duration(seconds: 3),
        leaseRenewalInterval: const Duration(milliseconds: 500),
        leasePollInterval: const Duration(milliseconds: 10),
      );
      packsB = GlobeSqliteOfflineTilePackStore(
        payloadsB,
        leaseDuration: const Duration(seconds: 3),
        leaseRenewalInterval: const Duration(milliseconds: 500),
        leasePollInterval: const Duration(milliseconds: 10),
      );
    });

    tearDown(() {
      payloadsA.close();
      payloadsB.close();
      directory.deleteSync(recursive: true);
    });

    const tile = GlobeTileCoordinate(zoom: 2, x: 1, y: 1);

    GlobeOfflineTilePackManifest manifest() =>
        GlobeOfflineTilePackManifest(
          packId: 'leased-pack',
          sourceId: 'source-a',
          sourceName: 'Source A',
          attribution: 'Attribution',
          region: const GlobeTileRegion(
            west: 10,
            south: -5,
            east: 15,
            north: 0,
          ),
          minZoom: 2,
          maxZoom: 2,
          tiles: const [tile],
          createdAt: DateTime.utc(2026, 12, 31),
        );

    test('serializes separate store instances and advances fencing token',
        () async {
      final firstEntered = Completer<void>();
      final releaseFirst = Completer<void>();
      final secondEntered = Completer<void>();
      var firstFence = 0;
      var secondFence = 0;

      final first = packsA.runExclusive('leased-pack', () async {
        firstFence = packsA.inspectLease('leased-pack').fencingToken;
        firstEntered.complete();
        await releaseFirst.future;
      });
      await firstEntered.future;

      expect(packsB.inspectLease('leased-pack').isHeld, isTrue);

      final second = packsB.runExclusive('leased-pack', () async {
        secondFence = packsB.inspectLease('leased-pack').fencingToken;
        secondEntered.complete();
      });

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(secondEntered.isCompleted, isFalse);

      releaseFirst.complete();
      await first;
      await second;

      expect(secondEntered.isCompleted, isTrue);
      expect(secondFence, greaterThan(firstFence));
      expect(packsA.inspectLease('leased-pack').isHeld, isFalse);
    });

    test('same-pack nested coordination reuses the current lease', () async {
      var callbackCount = 0;
      await packsA.runExclusive('nested-pack', () async {
        callbackCount++;
        await packsA.runExclusive('nested-pack', () async {
          callbackCount++;
        });
      });
      expect(callbackCount, 2);
      expect(packsA.inspectLease('nested-pack').fencingToken, 1);
    });

    test('renews the lease while a long-running operation is active',
        () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      final operation = packsA.runExclusive('renewing-pack', () async {
        entered.complete();
        await release.future;
      });
      await entered.future;
      final initialExpiry = packsA.inspectLease('renewing-pack').expiresAt!;

      await Future<void>.delayed(const Duration(milliseconds: 600));

      final renewed = packsB.inspectLease('renewing-pack');
      expect(renewed.isHeld, isTrue);
      expect(renewed.expiresAt!.isAfter(initialExpiry), isTrue);

      release.complete();
      await operation;
    });

    test('expired owner is fenced and cannot commit after takeover',
        () async {
      await packsA.saveManifest(manifest());

      final oldEntered = Completer<void>();
      final releaseOld = Completer<void>();
      final oldOperation = packsA.runExclusive('leased-pack', () async {
        oldEntered.complete();
        await releaseOld.future;
        await packsA.writeTile(
          'leased-pack',
          tile,
          Uint8List.fromList([1]),
        );
      });
      await oldEntered.future;

      final oldFence = packsB.inspectLease('leased-pack').fencingToken;
      payloadsB.database.execute(
        'UPDATE globe_offline_tile_pack_leases SET expires_at_ms = 0 '
        'WHERE pack_id = ?',
        ['leased-pack'],
      );
      expect(packsB.inspectLease('leased-pack').isExpired, isTrue);

      await packsB.runExclusive('leased-pack', () async {
        expect(
          packsB.inspectLease('leased-pack').fencingToken,
          greaterThan(oldFence),
        );
        await packsB.writeTile(
          'leased-pack',
          tile,
          Uint8List.fromList([2]),
        );
      });

      releaseOld.complete();
      await expectLater(oldOperation, throwsA(isA<StateError>()));
      expect(await packsB.readTile('leased-pack', tile), [2]);
    });

    test('reports absent and released lease without exposing a token',
        () async {
      final absent = packsA.inspectLease('never-leased');
      expect(absent.isHeld, isFalse);
      expect(absent.isExpired, isFalse);
      expect(absent.expiresAt, isNull);

      await packsA.runExclusive('leased-pack', () async {
        expect(packsA.inspectLease('leased-pack').isHeld, isTrue);
      });

      final released = packsB.inspectLease('leased-pack');
      expect(released.isHeld, isFalse);
      expect(released.isExpired, isFalse);
      expect(released.fencingToken, 1);
    });

    test('pack id reuse never resets its fencing generation', () async {
      await packsA.saveManifest(manifest());
      final beforeDelete = packsA.inspectLease('leased-pack').fencingToken;

      await packsA.deletePack('leased-pack');
      final afterDelete = packsB.inspectLease('leased-pack').fencingToken;
      expect(afterDelete, greaterThan(beforeDelete));
      expect(packsB.inspectLease('leased-pack').isHeld, isFalse);

      await packsB.saveManifest(manifest());
      expect(
        packsB.inspectLease('leased-pack').fencingToken,
        greaterThan(afterDelete),
      );
    });

    test('rejects invalid lease timing configuration', () {
      expect(
        () => GlobeSqliteOfflineTilePackStore(
          payloadsA,
          leaseDuration: const Duration(milliseconds: 10),
          leaseRenewalInterval: const Duration(milliseconds: 10),
        ),
        throwsArgumentError,
      );
    });
  });
}
