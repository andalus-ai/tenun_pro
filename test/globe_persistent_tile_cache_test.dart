import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _MemoryPersistentStore implements GlobePersistentTileCacheStore {
  final Map<String, GlobePersistentTileCacheEntry> entries = {};
  bool failWrites = false;

  @override
  Future<GlobePersistentTileCacheEntry?> read(String key) async =>
      entries[key]?.copy();

  @override
  Future<void> writeAtomically(GlobePersistentTileCacheEntry entry) async {
    if (failWrites) throw StateError('write failed');
    entries[entry.key] = entry.copy();
  }

  @override
  Future<bool> remove(String key) async => entries.remove(key) != null;

  @override
  Future<int> clearNamespace(String namespacePrefix) async {
    final keys = entries.keys
        .where((key) => key.startsWith(namespacePrefix))
        .toList(growable: false);
    for (final key in keys) {
      entries.remove(key);
    }
    return keys.length;
  }
}

void main() {
  group('GlobePersistentTileCache', () {
    test('round trips bytes and actual provider provenance', () async {
      final store = _MemoryPersistentStore();
      final cache = GlobePersistentTileCache(
        store: store,
        namespace: 'production-v1',
      );
      const provenance = GlobeTileProvenance(
        sourceId: 'fallback',
        sourceName: 'Fallback provider',
        attribution: 'Fallback attribution',
        license: 'CC-BY-4.0',
      );

      await cache.writeTileEntry(
        'base/3/2/1',
        GlobeTileLoadResult(
          bytes: Uint8List.fromList([1, 2, 3]),
          provenance: provenance,
        ),
      );

      final restored = await cache.readTileEntry('base/3/2/1');
      expect(restored?.bytes, [1, 2, 3]);
      expect(restored?.provenance?.sourceId, 'fallback');
      expect(restored?.provenance?.license, 'CC-BY-4.0');
      expect(store.entries.keys, ['production-v1/base/3/2/1']);
    });

    test('isolates namespaces and clears only its own entries', () async {
      final store = _MemoryPersistentStore();
      final production = GlobePersistentTileCache(
        store: store,
        namespace: 'production',
      );
      final staging = GlobePersistentTileCache(
        store: store,
        namespace: 'staging',
      );
      await production.write('tiles/0/0/0', Uint8List.fromList([1]));
      await staging.write('tiles/0/0/0', Uint8List.fromList([2]));

      expect(await production.clear(), 1);
      expect(await production.read('tiles/0/0/0'), isNull);
      expect(await staging.read('tiles/0/0/0'), [2]);
    });

    test('namespace clear preserves other hot-cache entries', () async {
      final store = _MemoryPersistentStore();
      final hot = GlobeMemoryTileCache();
      final production = GlobePersistentTileCache(
        store: store,
        namespace: 'production',
        memoryCache: hot,
      );
      final staging = GlobePersistentTileCache(
        store: store,
        namespace: 'staging',
        memoryCache: hot,
      );
      await production.write('tiles/0/0/0', Uint8List.fromList([1]));
      await staging.write('tiles/0/0/0', Uint8List.fromList([2]));

      expect(await production.clear(), 1);
      expect(await hot.read('production/tiles/0/0/0'), isNull);
      expect(await staging.read('tiles/0/0/0'), [2]);
    });

    test('older schema is invalidated; newer schema is preserved', () async {
      final store = _MemoryPersistentStore();
      final cache = GlobePersistentTileCache(
        store: store,
        namespace: 'app',
      );
      final oldKey = 'app/tiles/0/0/0';
      store.entries[oldKey] = GlobePersistentTileCacheEntry(
        key: oldKey,
        bytes: Uint8List.fromList([1]),
        schemaVersion: 0,
        createdAt: DateTime.utc(2025),
      );
      // Version zero is a legacy entry; future schemas are retained but ignored.
      final futureKey = 'app/tiles/1/0/0';
      store.entries[futureKey] = GlobePersistentTileCacheEntry(
        key: futureKey,
        bytes: Uint8List.fromList([2]),
        schemaVersion: GlobePersistentTileCache.currentSchemaVersion + 1,
        createdAt: DateTime.utc(2025),
      );

      expect(await cache.read('tiles/0/0/0'), isNull);
      expect(store.entries, isNot(contains(oldKey)));
      expect(await cache.read('tiles/1/0/0'), isNull);
      expect(store.entries, contains(futureKey));
    });

    test('does not populate hot cache when durable write fails', () async {
      final store = _MemoryPersistentStore()..failWrites = true;
      final hot = GlobeMemoryTileCache();
      final cache = GlobePersistentTileCache(
        store: store,
        namespace: 'app',
        memoryCache: hot,
      );

      await expectLater(
        cache.write('tiles/0/0/0', Uint8List.fromList([9])),
        throwsStateError,
      );
      expect(await hot.read('app/tiles/0/0/0'), isNull);
    });

    test('uses defensive copies across store boundaries', () async {
      final store = _MemoryPersistentStore();
      final cache = GlobePersistentTileCache(
        store: store,
        namespace: 'app',
      );
      final input = Uint8List.fromList([4, 5]);
      await cache.write('tiles/0/0/0', input);
      input[0] = 99;

      final output = (await cache.read('tiles/0/0/0'))!;
      expect(output, [4, 5]);
      output[1] = 99;
      expect(await cache.read('tiles/0/0/0'), [4, 5]);
    });
  });
}
