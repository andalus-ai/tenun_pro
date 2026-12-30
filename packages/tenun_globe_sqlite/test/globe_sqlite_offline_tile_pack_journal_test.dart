import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';

void main() {
  group('GlobeSqliteOfflineTilePackStore journal', () {
    late Directory directory;
    late GlobeSqliteTilePayloadStore payloads;
    late GlobeSqliteOfflineTilePackStore packs;

    setUp(() {
      directory = Directory.systemTemp.createTempSync('tenun-pack-journal-');
      payloads = GlobeSqliteTilePayloadStore.open(
        '${directory.path}/tiles.sqlite',
      );
      packs = GlobeSqliteOfflineTilePackStore(payloads);
    });

    tearDown(() {
      payloads.close();
      directory.deleteSync(recursive: true);
    });

    const tile = GlobeTileCoordinate(zoom: 3, x: 2, y: 4);

    GlobeOfflineTilePackManifest manifest({
      Iterable<GlobeTileCoordinate> tiles = const [tile],
    }) =>
        GlobeOfflineTilePackManifest(
          packId: 'journal-pack',
          sourceId: 'source-a',
          sourceName: 'Source A',
          attribution: 'Map data attribution',
          region: const GlobeTileRegion(
            west: 10,
            south: -5,
            east: 15,
            north: 0,
          ),
          minZoom: 3,
          maxZoom: 3,
          tiles: tiles,
          createdAt: DateTime.utc(2026, 12, 30),
        );

    GlobeOfflineTilePackJournal journal({
      GlobeOfflineTilePackManifest? forManifest,
      GlobeOfflineTilePackJournalStatus status =
          GlobeOfflineTilePackJournalStatus.inProgress,
      Iterable<GlobeTileCoordinate> committedTiles = const [tile],
    }) =>
        GlobeOfflineTilePackJournal(
          manifest: forManifest ?? manifest(),
          status: status,
          committedTiles: committedTiles,
          updatedAt: DateTime.utc(2026, 12, 30, 10, 15),
        );

    test('persists a complete checkpoint across database reopen', () async {
      final plan = manifest();
      await packs.saveManifest(plan);
      await packs.writeTile('journal-pack', tile, Uint8List.fromList([1, 2, 3]));
      await packs.writeJournal(journal(forManifest: plan));

      payloads.close();
      payloads = GlobeSqliteTilePayloadStore.open(
        '${directory.path}/tiles.sqlite',
      );
      packs = GlobeSqliteOfflineTilePackStore(payloads);

      final restored = await packs.readJournal('journal-pack');
      expect(restored, isNotNull);
      expect(restored!.manifest.matches(plan), isTrue);
      expect(restored.status, GlobeOfflineTilePackJournalStatus.inProgress);
      expect(restored.committedTiles, [tile]);
      expect(restored.updatedAt, DateTime.utc(2026, 12, 30, 10, 15));
      expect(await packs.readTile('journal-pack', tile), [1, 2, 3]);
    });

    test('atomically deletes the journal with the pack', () async {
      final plan = manifest();
      await packs.saveManifest(plan);
      await packs.writeTile('journal-pack', tile, Uint8List.fromList([4, 5, 6]));
      await packs.writeJournal(journal(forManifest: plan));

      await packs.deletePack('journal-pack');

      expect(await packs.readManifest('journal-pack'), isNull);
      expect(await packs.readJournal('journal-pack'), isNull);
      expect(await payloads.listPayloadKeys('offline-pack:journal-pack'), isEmpty);
    });

    test('rolls back journal deletion when pack owner cleanup fails', () async {
      final plan = manifest();
      await packs.saveManifest(plan);
      await packs.writeTile('journal-pack', tile, Uint8List.fromList([7, 8, 9]));
      await packs.writeJournal(journal(forManifest: plan));
      payloads.database.execute('''
        CREATE TRIGGER reject_journal_pack_owner_delete
        BEFORE DELETE ON globe_tile_payload_owners
        WHEN OLD.owner_id = 'offline-pack:journal-pack'
        BEGIN SELECT RAISE(ABORT, 'injected failure'); END
      ''');

      await expectLater(packs.deletePack('journal-pack'), throwsA(anything));

      expect(await packs.readManifest('journal-pack'), isNotNull);
      expect(await packs.readJournal('journal-pack'), isNotNull);
      expect(await packs.readTile('journal-pack', tile), [7, 8, 9]);
    });

    test('rejects a journal for a plan different from the saved manifest',
        () async {
      final saved = manifest();
      await packs.saveManifest(saved);
      final changed = manifest(
        tiles: const [GlobeTileCoordinate(zoom: 3, x: 3, y: 4)],
      );

      await expectLater(
        packs.writeJournal(journal(forManifest: changed)),
        throwsStateError,
      );
      expect(await packs.readJournal('journal-pack'), isNull);
    });

    test('fails closed on an unknown journal format version', () async {
      final plan = manifest();
      await packs.saveManifest(plan);
      await packs.writeJournal(journal(forManifest: plan));
      payloads.database.execute(
        'UPDATE globe_offline_tile_pack_journals SET journal_json = ? '
        'WHERE pack_id = ?',
        ['{"formatVersion":99}', 'journal-pack'],
      );

      await expectLater(
        packs.readJournal('journal-pack'),
        throwsFormatException,
      );
    });

    test('upgrades an existing schema version 3 database', () async {
      payloads.database.execute(
        'DROP TABLE globe_offline_tile_pack_leases',
      );
      payloads.database.execute('PRAGMA user_version = 3');
      payloads.close();

      payloads = GlobeSqliteTilePayloadStore.open(
        '${directory.path}/tiles.sqlite',
      );
      packs = GlobeSqliteOfflineTilePackStore(payloads);

      final version = payloads.database
          .select('PRAGMA user_version')
          .single['user_version'];
      expect(version, 4);
      await packs.saveManifest(manifest());
      expect(packs.inspectLease('journal-pack').isHeld, isFalse);
    });

    test('upgrades an existing schema version 2 database', () async {
      payloads.database.execute(
        'DROP TABLE globe_offline_tile_pack_journals',
      );
      payloads.database.execute('PRAGMA user_version = 2');
      payloads.close();

      payloads = GlobeSqliteTilePayloadStore.open(
        '${directory.path}/tiles.sqlite',
      );
      packs = GlobeSqliteOfflineTilePackStore(payloads);

      final version = payloads.database
          .select('PRAGMA user_version')
          .single['user_version'];
      expect(version, 4);
      await packs.saveManifest(manifest());
      await packs.writeJournal(journal());
      expect(await packs.readJournal('journal-pack'), isNotNull);
    });
  });
}
