import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _QuotaStore
    implements
        GlobeOfflineTilePackCatalog,
        GlobeOfflineTilePackRetentionStore,
        GlobeOfflineTilePackUseRegistry,
        GlobeOfflineTilePackOperationCoordinator {
  final manifests = <String, GlobeOfflineTilePackManifest>{};
  final tiles = <String, Uint8List>{};
  final retention = <String, GlobeOfflineTilePackRetention>{};
  final inUse = <String>{};
  final _tails = <String, Future<void>>{};

  String _key(String id, GlobeTileCoordinate tile) =>
      '$id/${tile.zoom}/${tile.x}/${tile.y}';

  @override
  Future<T> runExclusive<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    final previous = _tails[packId] ?? Future<void>.value();
    final release = Completer<void>();
    _tails[packId] = release.future;
    await previous;
    try {
      return await operation();
    } finally {
      release.complete();
      if (identical(_tails[packId], release.future)) _tails.remove(packId);
    }
  }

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
  Future<Uint8List?> readTile(
    String packId,
    GlobeTileCoordinate coordinate,
  ) async =>
      tiles[_key(packId, coordinate)];

  @override
  Future<void> deletePack(String packId) async {
    manifests.remove(packId);
    tiles.removeWhere((key, _) => key.startsWith('$packId/'));
    retention.remove(packId);
  }

  @override
  Future<GlobeOfflineTilePackRetention?> readRetention(String packId) async =>
      retention[packId];

  @override
  Future<void> writeRetention(
    String packId,
    GlobeOfflineTilePackRetention value,
  ) async {
    retention[packId] = value;
  }

  @override
  Future<bool> isPackInUse(String packId) async => inUse.contains(packId);
}

GlobeOfflineTilePackManifest _manifest(String id, DateTime createdAt) {
  return GlobeOfflineTilePackManifest(
    packId: id,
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
    tiles: const [GlobeTileCoordinate(zoom: 1, x: 0, y: 0)],
    createdAt: createdAt,
  );
}

Future<void> _seed(
  _QuotaStore store,
  String id,
  int bytes,
  DateTime createdAt, {
  bool pinned = false,
  DateTime? accessedAt,
  bool inUse = false,
}) async {
  final manifest = _manifest(id, createdAt);
  await store.saveManifest(manifest);
  await store.writeTile(
    id,
    manifest.tiles.single,
    Uint8List.fromList(List<int>.filled(bytes, 1)),
  );
  await store.writeRetention(
    id,
    GlobeOfflineTilePackRetention(
      isPinned: pinned,
      lastAccessedAt: accessedAt,
    ),
  );
  if (inUse) store.inUse.add(id);
}

void main() {
  group('GlobeOfflineTilePackLifecycle quota eviction', () {
    test('evicts least-recently-used packs until the byte budget is met',
        () async {
      final store = _QuotaStore();
      await _seed(store, 'old', 3, DateTime.utc(2026, 1));
      await _seed(
        store,
        'middle',
        4,
        DateTime.utc(2026, 2),
        accessedAt: DateTime.utc(2026, 4),
      );
      await _seed(
        store,
        'new',
        5,
        DateTime.utc(2026, 3),
        accessedAt: DateTime.utc(2026, 5),
      );

      final result = await GlobeOfflineTilePackLifecycle(store)
          .evictToQuota(maxBytes: 9);

      expect(result.bytesBefore, 12);
      expect(result.bytesAfter, 9);
      expect(result.evictedPackIds, ['old']);
      expect(result.quotaMet, isTrue);
      expect(store.manifests.keys, containsAll(['middle', 'new']));
    });

    test('never evicts pinned, in-use, or explicitly protected packs',
        () async {
      final store = _QuotaStore();
      await _seed(store, 'pinned', 3, DateTime.utc(2026, 1), pinned: true);
      await _seed(store, 'active', 4, DateTime.utc(2026, 2), inUse: true);
      await _seed(store, 'workflow', 5, DateTime.utc(2026, 3));

      final result = await GlobeOfflineTilePackLifecycle(store).evictToQuota(
        maxBytes: 0,
        protectedPackIds: {'workflow'},
      );

      expect(result.evictedPackIds, isEmpty);
      expect(result.bytesAfter, 12);
      expect(result.quotaMet, isFalse);
      expect(result.protectedPackIds,
          containsAll(['pinned', 'active', 'workflow']));
      expect(store.manifests.length, 3);
    });

    test('records access and pin state without losing the other field',
        () async {
      final store = _QuotaStore();
      await _seed(store, 'pack', 2, DateTime.utc(2026));
      final lifecycle = GlobeOfflineTilePackLifecycle(store);

      await lifecycle.setPinned('pack', true);
      final access = DateTime.utc(2026, 6);
      await lifecycle.recordAccess('pack', accessedAt: access);

      final value = await store.readRetention('pack');
      expect(value!.isPinned, isTrue);
      expect(value.lastAccessedAt, access);
    });

    test('rejects negative budgets', () async {
      final store = _QuotaStore();
      await expectLater(
        GlobeOfflineTilePackLifecycle(store).evictToQuota(maxBytes: -1),
        throwsArgumentError,
      );
    });
  });
}
