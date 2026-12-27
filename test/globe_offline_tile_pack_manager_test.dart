import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _MemoryPackStore
    implements
        GlobeOfflineTilePackCatalog,
        GlobeOfflineTilePackAtomicWriter,
        GlobeOfflineTilePackOperationCoordinator,
        GlobeOfflineTilePackJournalStore,
        GlobeOfflineTilePackTileReconciler {
  final manifests = <String, GlobeOfflineTilePackManifest>{};
  final tiles = <String, Uint8List>{};
  final journals = <String, GlobeOfflineTilePackJournal>{};
  int? failOnJournalWriteNumber;
  int journalWriteCount = 0;
  final _operationTails = <String, Future<void>>{};

  @override
  Future<T> runExclusive<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    final previous = _operationTails[packId] ?? Future<void>.value();
    final release = Completer<void>();
    _operationTails[packId] = release.future;
    await previous;
    try {
      return await operation();
    } finally {
      release.complete();
      if (identical(_operationTails[packId], release.future)) {
        _operationTails.remove(packId);
      }
    }
  }

  String _key(String packId, GlobeTileCoordinate tile) =>
      '$packId/${tile.zoom}/${tile.x}/${tile.y}';

  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) async {
    manifests[manifest.packId] = manifest;
  }

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) async =>
      manifests[packId];

  @override
  Future<List<GlobeOfflineTilePackManifest>> listManifests() async =>
      manifests.values.toList();

  @override
  Future<void> writeTile(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) async {
    tiles[_key(packId, coordinate)] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> writeTileAtomically(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) =>
      writeTile(packId, coordinate, bytes);

  @override
  Future<Uint8List?> readTile(
    String packId,
    GlobeTileCoordinate coordinate,
  ) async {
    final bytes = tiles[_key(packId, coordinate)];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<GlobeOfflineTilePackJournal?> readJournal(String packId) async =>
      journals[packId];

  @override
  Future<void> writeJournal(GlobeOfflineTilePackJournal journal) async {
    journalWriteCount++;
    if (journalWriteCount == failOnJournalWriteNumber) {
      throw StateError('journal storage unavailable');
    }
    journals[journal.manifest.packId] = journal;
  }

  @override
  Future<int> removeUnreferencedTiles(
    String packId,
    Set<GlobeTileCoordinate> retainedTiles,
  ) async {
    final prefix = '$packId/';
    final retainedKeys = retainedTiles.map((tile) => _key(packId, tile)).toSet();
    final staleKeys = tiles.keys
        .where((key) => key.startsWith(prefix) && !retainedKeys.contains(key))
        .toList();
    for (final key in staleKeys) {
      tiles.remove(key);
    }
    return staleKeys.length;
  }

  @override
  Future<void> deletePack(String packId) async {
    manifests.remove(packId);
    tiles.removeWhere((key, _) => key.startsWith('$packId/'));
    journals.remove(packId);
  }
}

class _FakeTileSource implements GlobeRasterTileSource {
  _FakeTileSource({
    this.payloadSize = 3,
    this.delay = Duration.zero,
    this.failFirstAttempt = false,
    this.onLoadStarted,
  });

  final int payloadSize;
  final Duration delay;
  final bool failFirstAttempt;
  final Completer<void>? onLoadStarted;
  final calls = <GlobeTileCoordinate, int>{};
  int active = 0;
  int maxActive = 0;

  @override
  GlobeTileSourceMetadata get metadata => const GlobeTileSourceMetadata(
        id: 'source',
        name: 'Source',
        attribution: 'Attribution',
        minZoom: 0,
        maxZoom: 4,
      );

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async {
    calls.update(
      request.coordinate,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final attempt = calls[request.coordinate]!;
    if (failFirstAttempt && attempt == 1) {
      throw StateError('temporary failure');
    }
    active++;
    if (active > maxActive) maxActive = active;
    if (onLoadStarted != null && !onLoadStarted!.isCompleted) {
      onLoadStarted!.complete();
    }
    try {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      return Uint8List(payloadSize);
    } finally {
      active--;
    }
  }
}

class _TestDigest implements GlobeOfflineTilePackDigest {
  @override
  String get algorithm => 'test-sum-v1';
  @override
  String digest(Uint8List bytes) =>
      '${bytes.fold<int>(0, (sum, byte) => sum + byte)}:${bytes.length}';
}

GlobeOfflineTilePackManifest _manifest(
  List<GlobeTileCoordinate> tiles, {
  Iterable<GlobeOfflineTilePackTileIntegrity> integrity = const [],
}) =>
    GlobeOfflineTilePackManifest(
      packId: 'pack',
      sourceId: 'source',
      sourceName: 'Source',
      attribution: 'Attribution',
      region: const GlobeTileRegion(
        west: -10,
        south: -10,
        east: 10,
        north: 10,
      ),
      minZoom: 1,
      maxZoom: 1,
      tiles: tiles,
      createdAt: DateTime.utc(2026),
      integrity: integrity,
    );

void main() {
  group('GlobeOfflineTilePackManager', () {
    test('downloads with bounded concurrency and reports progress', () async {
      final tiles = List.generate(
        4,
        (index) => GlobeTileCoordinate(zoom: 1, x: index % 2, y: index ~/ 2),
      );
      final source = _FakeTileSource(delay: const Duration(milliseconds: 5));
      final store = _MemoryPackStore();
      final progress = <GlobeOfflineTilePackProgress>[];
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      final result = await manager.download(
        manifest: _manifest(tiles),
        maxConcurrentDownloads: 2,
        onProgress: progress.add,
      );

      expect(result.status, GlobeOfflineTilePackDownloadStatus.completed);
      expect(result.downloadedTiles, 4);
      expect(result.reusedTiles, 0);
      expect(result.bytesStored, 12);
      expect(source.maxActive, 2);
      expect(progress.last.completedTiles, 4);
      expect(progress.last.fraction, 1);
      expect(store.tiles.length, 4);
    });

    test('downloads higher-priority tiles before lower-priority tiles', () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 1),
      ];
      final source = _FakeTileSource();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );

      final result = await manager.download(
        manifest: _manifest(tiles),
        maxConcurrentDownloads: 1,
        priority: (tile) => tile.x == 1 ? 0 : 10,
      );

      expect(result.isComplete, isTrue);
      expect(source.calls.keys.first, tiles[1]);
      expect(source.calls.keys.toList(), [tiles[1], tiles[0], tiles[2]]);
    });

    test('pause holds queued work and resume continues from durable state',
        () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
      ];
      final source = _FakeTileSource();
      final store = _MemoryPackStore();
      final control = GlobeOfflineTilePackDownloadControl()..pause();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      final pending = manager.download(
        manifest: _manifest(tiles),
        control: control,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(source.calls, isEmpty);
      expect(control.isPaused, isTrue);
      expect(
        (await store.readJournal('pack'))!.status,
        GlobeOfflineTilePackJournalStatus.inProgress,
      );

      control.resume();
      final result = await pending;

      expect(result.isComplete, isTrue);
      expect(result.downloadedTiles, 2);
      expect(source.calls.length, 2);
      expect(control.isPaused, isFalse);
    });

    test('cancellation wakes a paused download without fetching tiles',
        () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final source = _FakeTileSource();
      final control = GlobeOfflineTilePackDownloadControl()..pause();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );

      final pending = manager.download(
        manifest: _manifest([tile]),
        control: control,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      control.cancel();

      final result = await pending;
      expect(result.status, GlobeOfflineTilePackDownloadStatus.cancelled);
      expect(source.calls, isEmpty);
      expect(control.isPaused, isFalse);
    });

    test('resumes by reusing already persisted tile payloads', () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
      ];
      final source = _FakeTileSource();
      final store = _MemoryPackStore();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      final first = await manager.download(manifest: _manifest(tiles));
      final second = await manager.download(manifest: _manifest(tiles));

      expect(first.downloadedTiles, 2);
      expect(second.downloadedTiles, 0);
      expect(second.reusedTiles, 2);
      expect(source.calls.values, everyElement(1));
    });

    test('writes durable checkpoints and completes the journal', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final store = _MemoryPackStore();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: _FakeTileSource()),
        store: store,
      );

      final result = await manager.download(manifest: _manifest([tile]));
      final journal = await store.readJournal('pack');

      expect(result.isComplete, isTrue);
      expect(journal!.status, GlobeOfflineTilePackJournalStatus.completed);
      expect(journal.committedTiles, [tile]);
    });

    test('recovers an interrupted journal from the actual stored payloads', () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
      ];
      final manifest = _manifest(tiles);
      final store = _MemoryPackStore();
      // Simulate a crash after the first tile was committed but before the
      // journal checkpoint reached durable storage.
      await store.saveManifest(manifest);
      await store.writeTile('pack', tiles.first, Uint8List(3));
      await store.writeJournal(
        GlobeOfflineTilePackJournal(
          manifest: manifest,
          status: GlobeOfflineTilePackJournalStatus.inProgress,
          committedTiles: const [],
          updatedAt: DateTime.utc(2026),
        ),
      );
      final source = _FakeTileSource();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      final result = await manager.download(manifest: manifest);
      final journal = await store.readJournal('pack');

      expect(result.recoveredFromJournal, isTrue);
      expect(result.reusedTiles, 1);
      expect(result.downloadedTiles, 1);
      expect(source.calls.keys, [tiles.last]);
      expect(journal!.status, GlobeOfflineTilePackJournalStatus.completed);
      expect(journal.committedTiles.toSet(), tiles.toSet());
    });

    test('surfaces journal write failure and recovers committed tile on retry', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final store = _MemoryPackStore()..failOnJournalWriteNumber = 2;
      final source = _FakeTileSource();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      await expectLater(
        manager.download(manifest: _manifest([tile])),
        throwsA(isA<GlobeOfflineTilePackJournalWriteException>()),
      );
      expect(await store.readTile('pack', tile), isNotNull);
      expect(
        (await store.readJournal('pack'))!.status,
        GlobeOfflineTilePackJournalStatus.inProgress,
      );

      store.failOnJournalWriteNumber = null;
      final resumed = await manager.download(manifest: _manifest([tile]));

      expect(resumed.recoveredFromJournal, isTrue);
      expect(resumed.reusedTiles, 1);
      expect(resumed.downloadedTiles, 0);
      expect(resumed.isComplete, isTrue);
      expect(source.calls[tile], 1);
    });

    test('prunes orphan payloads when a pack id is reused for a new plan', () async {
      final oldTile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final retainedTile = const GlobeTileCoordinate(zoom: 1, x: 1, y: 0);
      final orphanTile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 1);
      final store = _MemoryPackStore();
      await store.saveManifest(_manifest([oldTile]));
      await store.writeTile('pack', oldTile, Uint8List.fromList([1]));
      // Also simulate a payload orphaned by a crash in an earlier operation.
      await store.writeTile('pack', orphanTile, Uint8List.fromList([2]));

      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: _FakeTileSource()),
        store: store,
      );
      final result = await manager.download(
        manifest: _manifest([retainedTile]),
      );

      expect(result.isComplete, isTrue);
      expect(result.prunedTiles, 2);
      expect(await store.readTile('pack', oldTile), isNull);
      expect(await store.readTile('pack', orphanTile), isNull);
      expect(await store.readTile('pack', retainedTile), isNotNull);
      expect((await store.readManifest('pack'))!.tiles, [retainedTile]);
    });

    test('restarts journal when the saved plan no longer matches', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final oldManifest = _manifest([tile]);
      final store = _MemoryPackStore();
      await store.writeJournal(
        GlobeOfflineTilePackJournal(
          manifest: oldManifest,
          status: GlobeOfflineTilePackJournalStatus.inProgress,
          committedTiles: [tile],
          updatedAt: DateTime.utc(2026),
        ),
      );
      final changedManifest = GlobeOfflineTilePackManifest(
        packId: oldManifest.packId,
        sourceId: oldManifest.sourceId,
        sourceName: oldManifest.sourceName,
        attribution: oldManifest.attribution,
        region: oldManifest.region,
        minZoom: oldManifest.minZoom,
        maxZoom: oldManifest.maxZoom,
        tiles: const [GlobeTileCoordinate(zoom: 1, x: 1, y: 0)],
        createdAt: oldManifest.createdAt,
      );
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: _FakeTileSource()),
        store: store,
      );

      final result = await manager.download(manifest: changedManifest);

      expect(result.recoveredFromJournal, isFalse);
      expect(result.isComplete, isTrue);
      expect((await store.readJournal('pack'))!.manifest.tiles, changedManifest.tiles);
    });

    test('serializes acquisition across managers sharing a store', () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
      ];
      final source = _FakeTileSource(delay: const Duration(milliseconds: 5));
      final store = _MemoryPackStore();
      final firstManager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );
      final secondManager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );

      final results = await Future.wait([
        firstManager.download(manifest: _manifest(tiles)),
        secondManager.download(manifest: _manifest(tiles)),
      ]);

      expect(
        results.map((result) => result.downloadedTiles).reduce((a, b) => a + b),
        2,
      );
      expect(
        results.map((result) => result.reusedTiles).reduce((a, b) => a + b),
        2,
      );
      expect(source.calls.values, everyElement(1));
      expect(store.tiles.length, 2);
    });

    test('retries failed requests and stores successful retry payloads', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final source = _FakeTileSource(failFirstAttempt: true);
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );

      final stopwatch = Stopwatch()..start();
      final result = await manager.download(
        manifest: _manifest([tile]),
        maxRetries: 1,
        retryBackoff: const GlobeOfflineTilePackRetryBackoff(
          initialDelay: Duration(milliseconds: 10),
          maximumDelay: Duration(milliseconds: 10),
        ),
      );
      stopwatch.stop();

      expect(result.isComplete, isTrue);
      expect(result.downloadedTiles, 1);
      expect(source.calls[tile], 2);
      expect(stopwatch.elapsed, greaterThanOrEqualTo(
        const Duration(milliseconds: 10),
      ));
    });

    test('enforces actual byte quota and reports tiles not acquired', () async {
      final tiles = [
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 1),
      ];
      final source = _FakeTileSource(payloadSize: 4);
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );

      final result = await manager.download(
        manifest: _manifest(tiles),
        maxConcurrentDownloads: 1,
        maxBytes: 5,
      );

      expect(
        result.status,
        GlobeOfflineTilePackDownloadStatus.completedWithErrors,
      );
      expect(result.downloadedTiles, 1);
      expect(result.bytesStored, 4);
      expect(result.failedTiles, 2);
    });

    test('honors pre-cancelled operation without fetching tiles', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final source = _FakeTileSource();
      final cancellation = GlobeOfflineTilePackCancellation()..cancel();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );

      final result = await manager.download(
        manifest: _manifest([tile]),
        cancellation: cancellation,
      );

      expect(result.status, GlobeOfflineTilePackDownloadStatus.cancelled);
      expect(result.downloadedTiles, 0);
      expect(source.calls, isEmpty);
    });

    test('rejects source mismatch and invalid worker/retry limits', () async {
      final source = _FakeTileSource();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: _MemoryPackStore(),
      );
      final manifest = _manifest([
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
      ]);

      await expectLater(
        manager.download(manifest: manifest, maxConcurrentDownloads: 0),
        throwsArgumentError,
      );
      await expectLater(
        manager.download(manifest: manifest, maxRetries: -1),
        throwsArgumentError,
      );
      await expectLater(
        manager.download(
          manifest: GlobeOfflineTilePackManifest(
            packId: 'other',
            sourceId: 'different-source',
            sourceName: 'Other',
            attribution: 'Attribution',
            region: manifest.region,
            minZoom: 1,
            maxZoom: 1,
            tiles: manifest.tiles,
            createdAt: manifest.createdAt,
          ),
        ),
        throwsArgumentError,
      );
    });
  });


  group('GlobeOfflineTilePackIntegrity', () {
    test('replaces corrupt resumed payloads after checksum verification', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final store = _MemoryPackStore();
      await store.writeTile('pack', tile, Uint8List.fromList([9, 9]));
      final manifest = _manifest([tile], integrity: [
        GlobeOfflineTilePackTileIntegrity(
          tile: tile, algorithm: 'test-sum-v1', digest: '0:3',
        ),
      ]);
      final source = _FakeTileSource();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
        digest: _TestDigest(),
      );
      final result = await manager.download(manifest: manifest);
      expect(result.corruptTiles, 1);
      expect(result.downloadedTiles, 1);
      expect(result.reusedTiles, 0);
      expect(result.isComplete, isTrue);
      expect(await store.readTile('pack', tile), Uint8List(3));
    });

    test('rejects checksum manifests without a matching verifier', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: _FakeTileSource()),
        store: _MemoryPackStore(),
      );
      final manifest = _manifest([tile], integrity: [
        GlobeOfflineTilePackTileIntegrity(
          tile: tile, algorithm: 'test-sum-v1', digest: '0:3',
        ),
      ]);
      await expectLater(manager.download(manifest: manifest), throwsStateError);
    });
  });

  group('GlobeOfflineTilePackLifecycle', () {
    test('lists manifests in deterministic newest-first order', () async {
      final store = _MemoryPackStore();
      final older = _manifest([
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
      ]);
      final newer = GlobeOfflineTilePackManifest(
        packId: 'newer',
        sourceId: older.sourceId,
        sourceName: older.sourceName,
        attribution: older.attribution,
        region: older.region,
        minZoom: older.minZoom,
        maxZoom: older.maxZoom,
        tiles: older.tiles,
        createdAt: DateTime.utc(2026, 2),
      );
      await store.saveManifest(older);
      await store.saveManifest(newer);

      final packs =
          await const GlobeOfflineTilePackLifecycle(store).listPacks();

      expect(packs.map((pack) => pack.packId), ['newer', 'pack']);
    });

    test('inspects complete, partial, and missing tile payloads', () async {
      final store = _MemoryPackStore();
      final manifest = _manifest([
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 0),
      ]);
      await store.saveManifest(manifest);
      final lifecycle = GlobeOfflineTilePackLifecycle(store);

      final empty = await lifecycle.inspectPack('pack');
      expect(empty!.availability, GlobeOfflineTilePackAvailability.missing);
      expect(empty.missingTiles, 2);

      await store.writeTile(
        'pack',
        manifest.tiles.first,
        Uint8List.fromList([1, 2, 3]),
      );
      final partial = await lifecycle.inspectPack('pack');
      expect(partial!.availability, GlobeOfflineTilePackAvailability.partial);
      expect(partial.presentTiles, 1);
      expect(partial.missingTiles, 1);
      expect(partial.encodedBytes, 3);
      expect(partial.fractionAvailable, 0.5);

      await store.writeTile(
        'pack',
        manifest.tiles.last,
        Uint8List.fromList([4, 5]),
      );
      final complete = await lifecycle.inspectPack('pack');
      expect(
        complete!.availability,
        GlobeOfflineTilePackAvailability.complete,
      );
      expect(complete.presentTiles, 2);
      expect(complete.encodedBytes, 5);
      expect(await lifecycle.inspectPack('unknown'), isNull);
    });

    test('deletion waits for an active acquisition on the same store', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final started = Completer<void>();
      final source = _FakeTileSource(
        delay: const Duration(milliseconds: 15),
        onLoadStarted: started,
      );
      final store = _MemoryPackStore();
      final manager = GlobeOfflineTilePackManager(
        repository: GlobeTileRepository(source: source),
        store: store,
      );
      final download = manager.download(manifest: _manifest([tile]));

      await started.future;
      await const GlobeOfflineTilePackLifecycle(store).deletePack('pack');
      await download;

      expect(store.manifests, isEmpty);
      expect(store.tiles, isEmpty);
    });

    test('deletes manifest and tile payloads together', () async {
      final store = _MemoryPackStore();
      final manifest = _manifest([
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
      ]);
      await store.saveManifest(manifest);
      await store.writeTile(
        'pack',
        manifest.tiles.single,
        Uint8List.fromList([1]),
      );

      await const GlobeOfflineTilePackLifecycle(store).deletePack('pack');

      expect(store.manifests, isEmpty);
      expect(store.tiles, isEmpty);
    });


    test('inspection distinguishes corrupt payloads with a verifier', () async {
      final tile = const GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final store = _MemoryPackStore();
      final manifest = _manifest([tile], integrity: [
        GlobeOfflineTilePackTileIntegrity(
          tile: tile, algorithm: 'test-sum-v1', digest: '0:3',
        ),
      ]);
      await store.saveManifest(manifest);
      await store.writeTile('pack', tile, Uint8List.fromList([2, 2, 2]));

      final inspection = await GlobeOfflineTilePackLifecycle(
        store, digest: _TestDigest(),
      ).inspectPack('pack');

      expect(inspection!.availability, GlobeOfflineTilePackAvailability.corrupt);
      expect(inspection.corruptTiles, 1);
      expect(inspection.presentTiles, 0);
    });
  });

  group('GlobeOfflineTilePackLegacyStore', () {
    test('reports unsupported manifest listing for legacy stores', () async {
      final store = _LegacyPackStore();
      await expectLater(
        const GlobeOfflineTilePackLifecycle(store).listPacks(),
        throwsUnsupportedError,
      );
    });
  });
}

class _LegacyPackStore implements GlobeOfflineTilePackStore {
  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) async {}

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) async =>
      null;

  @override
  Future<void> writeTile(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) async {}

  @override
  Future<Uint8List?> readTile(
    String packId,
    GlobeTileCoordinate coordinate,
  ) async => null;

  @override
  Future<void> deletePack(String packId) async {}
}
