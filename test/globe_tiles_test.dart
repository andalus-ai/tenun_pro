import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _FakeTileSource implements GlobeRasterTileSource {
  _FakeTileSource(this.metadata);

  @override
  final GlobeTileSourceMetadata metadata;

  int calls = 0;
  GlobeTileRequest? lastRequest;

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async {
    calls++;
    lastRequest = request;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return Uint8List.fromList([1, 2, 3]);
  }

  group('GlobeMemoryTileCache', () {
    test('evicts least-recently-used entries within the entry budget', () async {
      final cache = GlobeMemoryTileCache(maxEntries: 2, maxBytes: 100);
      await cache.write('a', Uint8List.fromList([1]));
      await cache.write('b', Uint8List.fromList([2]));
      expect(await cache.read('a'), [1]); // Touch a; b becomes least recent.
      await cache.write('c', Uint8List.fromList([3]));

      expect(await cache.read('a'), [1]);
      expect(await cache.read('b'), isNull);
      expect(await cache.read('c'), [3]);
      expect(cache.length, 2);
      expect(cache.residentBytes, 2);
    });

    test('enforces byte budget and skips oversized entries', () async {
      final cache = GlobeMemoryTileCache(maxEntries: 10, maxBytes: 4);
      await cache.write('a', Uint8List.fromList([1, 2, 3]));
      await cache.write('b', Uint8List.fromList([4, 5, 6]));

      expect(await cache.read('a'), isNull);
      expect(await cache.read('b'), [4, 5, 6]);
      expect(cache.residentBytes, 3);

      await cache.write('oversized', Uint8List(5));
      expect(await cache.read('oversized'), isNull);
      expect(cache.residentBytes, 3);
    });

    test('uses defensive copies and supports remove and clear', () async {
      final cache = GlobeMemoryTileCache(maxEntries: 4, maxBytes: 32);
      final input = Uint8List.fromList([7, 8]);
      await cache.write('tile', input);
      input[0] = 99;

      final firstRead = (await cache.read('tile'))!;
      expect(firstRead, [7, 8]);
      firstRead[1] = 99;
      expect(await cache.read('tile'), [7, 8]);

      expect(await cache.remove('tile'), isTrue);
      expect(await cache.remove('tile'), isFalse);
      await cache.write('another', Uint8List.fromList([1, 2, 3]));
      await cache.clear();
      expect(cache.length, 0);
      expect(cache.residentBytes, 0);
    });

    test('rejects non-positive cache limits', () {
      expect(
        () => GlobeMemoryTileCache(maxEntries: 0),
        throwsArgumentError,
      );
      expect(
        () => GlobeMemoryTileCache(maxBytes: 0),
        throwsArgumentError,
      );
    });
  });

}

class _FakeTileCache implements GlobeTileCache {
  final Map<String, Uint8List> values = {};

  @override
  Future<Uint8List?> read(String key) async => values[key];

  @override
  Future<void> write(String key, Uint8List bytes) async {
    values[key] = bytes;
  }
}

void main() {
  group('GlobeTileMath', () {
    test('maps geographic coordinates to XYZ tiles', () {
      expect(
        GlobeTileMath.fromGeographic(
          latitude: 0,
          longitude: 0,
          zoom: 1,
        ),
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 1),
      );
      expect(
        GlobeTileMath.fromGeographic(
          latitude: 0,
          longitude: -180,
          zoom: 2,
        ),
        const GlobeTileCoordinate(zoom: 2, x: 0, y: 2),
      );
    });

    test('clamps polar coordinates to the Web Mercator limit', () {
      final north = GlobeTileMath.fromGeographic(
        latitude: 90,
        longitude: 0,
        zoom: 3,
      );
      final south = GlobeTileMath.fromGeographic(
        latitude: -90,
        longitude: 0,
        zoom: 3,
      );
      expect(north.y, 0);
      expect(south.y, 7);
    });

    test('computes tile bounds', () {
      final bounds = GlobeTileMath.bounds(
        const GlobeTileCoordinate(zoom: 1, x: 1, y: 1),
      );
      expect(bounds.west, 0);
      expect(bounds.east, 180);
      expect(bounds.north, closeTo(0, 1e-9));
      expect(bounds.south, lessThan(-80));
    });

    test('rejects invalid tile addresses and zoom values', () {
      expect(
        () => GlobeTileMath.bounds(
          const GlobeTileCoordinate(zoom: 2, x: 4, y: 0),
        ),
        throwsRangeError,
      );
      expect(
        () => GlobeTileMath.fromGeographic(
          latitude: 0,
          longitude: 0,
          zoom: 31,
        ),
        throwsRangeError,
      );
    });
  });

  group('GlobeTileRepository', () {
    test('converts XYZ y to TMS y before source loading', () async {
      final source = _FakeTileSource(
        const GlobeTileSourceMetadata(
          id: 'demo',
          name: 'Demo tiles',
          attribution: 'Demo data',
          scheme: GlobeTileScheme.tms,
        ),
      );
      final repository = GlobeTileRepository(source: source);

      await repository.getTile(
        const GlobeTileCoordinate(zoom: 3, x: 2, y: 1),
      );

      expect(source.lastRequest?.sourceY, 6);
      expect(source.lastRequest?.coordinate.y, 1);
    });

    test('coalesces concurrent requests and writes to cache', () async {
      final source = _FakeTileSource(
        const GlobeTileSourceMetadata(
          id: 'demo',
          name: 'Demo tiles',
          attribution: 'Demo data',
        ),
      );
      final cache = _FakeTileCache();
      final repository = GlobeTileRepository(source: source, cache: cache);
      const tile = GlobeTileCoordinate(zoom: 2, x: 1, y: 1);

      final results = await Future.wait([
        repository.getTile(tile),
        repository.getTile(tile),
      ]);

      expect(source.calls, 1);
      expect(results.first, [1, 2, 3]);
      expect(cache.values, contains('demo/2/1/1'));

      await repository.getTile(tile);
      expect(source.calls, 1);
    });

    test('rejects zooms outside provider limits', () async {
      final source = _FakeTileSource(
        const GlobeTileSourceMetadata(
          id: 'demo',
          name: 'Demo tiles',
          attribution: 'Demo data',
          maxZoom: 4,
        ),
      );
      final repository = GlobeTileRepository(source: source);
      await expectLater(
        repository.getTile(
          const GlobeTileCoordinate(zoom: 5, x: 0, y: 0),
        ),
        throwsRangeError,
      );
    });
  });
}
