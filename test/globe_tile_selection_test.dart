import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

void main() {
  const source = GlobeTileSourceMetadata(
    id: 'test',
    name: 'Test tiles',
    attribution: 'Test data',
    minZoom: 0,
    maxZoom: 8,
  );

  group('GlobeTileSelector', () {
    test('returns a bounded set of valid XYZ tiles for a visible globe', () {
      final result = GlobeTileSelector.select(
        camera: const GlobeCamera(latitude: 0, longitude: 0),
        viewport: const Size(800, 600),
        source: source,
      );

      expect(result.tiles, isNotEmpty);
      expect(result.tiles.length, lessThanOrEqualTo(256));
      expect(result.zoom, inInclusiveRange(source.minZoom, source.maxZoom));
      for (final tile in result.tiles) {
        expect(tile.zoom, result.zoom);
        expect(tile.x, inInclusiveRange(0, (1 << result.zoom) - 1));
        expect(tile.y, inInclusiveRange(0, (1 << result.zoom) - 1));
      }
    });

    test('camera rotation changes the selected geographic tile region', () {
      final first = GlobeTileSelector.select(
        camera: const GlobeCamera(latitude: 0, longitude: 0),
        viewport: const Size(800, 600),
        source: source,
      );
      final rotated = GlobeTileSelector.select(
        camera: const GlobeCamera(latitude: 0, longitude: 120),
        viewport: const Size(800, 600),
        source: source,
      );

      expect(rotated.tiles.toSet(), isNot(equals(first.tiles.toSet())));
    });

    test('respects the tile budget and provider zoom limits', () {
      final result = GlobeTileSelector.select(
        camera: const GlobeCamera(zoom: 2.8),
        viewport: const Size(1600, 1200),
        source: source,
        maxTiles: 12,
        zoomBias: 4,
      );

      expect(result.tiles.length, lessThanOrEqualTo(12));
      expect(result.zoom, source.maxZoom);
    });

    test('returns an empty result for an empty viewport or tile budget', () {
      expect(
        GlobeTileSelector.select(
          camera: const GlobeCamera(),
          viewport: Size.zero,
          source: source,
        ).tiles,
        isEmpty,
      );
      expect(
        GlobeTileSelector.select(
          camera: const GlobeCamera(),
          viewport: const Size(400, 400),
          source: source,
          maxTiles: 0,
        ).tiles,
        isEmpty,
      );
    });
  });
}
