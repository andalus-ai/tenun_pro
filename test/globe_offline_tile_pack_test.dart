import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

const _source = GlobeTileSourceMetadata(
  id: 'test-source',
  name: 'Test tiles',
  attribution: 'Test attribution',
  license: 'Test license',
  minZoom: 0,
  maxZoom: 5,
);

void main() {
  group('GlobeOfflineTilePackPlanner', () {
    test('plans a world region at zoom zero', () {
      final plan = GlobeOfflineTilePackPlanner.plan(
        source: _source,
        region: const GlobeTileRegion(
          west: -180,
          south: -90,
          east: 180,
          north: 90,
        ),
        minZoom: 0,
        maxZoom: 0,
        estimatedBytesPerTile: 2048,
      );

      expect(plan.tileCount, 1);
      expect(plan.tiles.single, const GlobeTileCoordinate(zoom: 0, x: 0, y: 0));
      expect(plan.estimatedBytes, 2048);
    });

    test('splits antimeridian-crossing regions into both edge columns', () {
      final plan = GlobeOfflineTilePackPlanner.plan(
        source: _source,
        region: const GlobeTileRegion(
          west: 170,
          south: 0,
          east: -170,
          north: 0,
        ),
        minZoom: 2,
        maxZoom: 2,
      );

      expect(
        plan.tiles.toSet(),
        {
          const GlobeTileCoordinate(zoom: 2, x: 3, y: 2),
          const GlobeTileCoordinate(zoom: 2, x: 0, y: 2),
        },
      );
    });

    test('enumerates every requested zoom and returns deterministic order', () {
      final args = {
        'source': _source,
        'region': const GlobeTileRegion(
          west: -10,
          south: -10,
          east: 10,
          north: 10,
        ),
        'minZoom': 1,
        'maxZoom': 3,
      };
      final first = GlobeOfflineTilePackPlanner.plan(
        source: args['source']! as GlobeTileSourceMetadata,
        region: args['region']! as GlobeTileRegion,
        minZoom: args['minZoom']! as int,
        maxZoom: args['maxZoom']! as int,
      );
      final second = GlobeOfflineTilePackPlanner.plan(
        source: _source,
        region: const GlobeTileRegion(
          west: -10,
          south: -10,
          east: 10,
          north: 10,
        ),
        minZoom: 1,
        maxZoom: 3,
      );

      expect(first.tiles, second.tiles);
      expect(first.tiles.map((tile) => tile.zoom).toSet(), {1, 2, 3});
    });

    test('enforces provider zoom limits and maximum tile budget', () {
      const region = GlobeTileRegion(
        west: -180,
        south: -80,
        east: 180,
        north: 80,
      );
      expect(
        () => GlobeOfflineTilePackPlanner.plan(
          source: _source,
          region: region,
          minZoom: 0,
          maxZoom: 6,
        ),
        throwsArgumentError,
      );
      expect(
        () => GlobeOfflineTilePackPlanner.plan(
          source: _source,
          region: region,
          minZoom: 0,
          maxZoom: 3,
          maxTiles: 2,
        ),
        throwsStateError,
      );
    });

    test('rejects invalid region and estimate inputs', () {
      expect(
        () => GlobeOfflineTilePackPlanner.plan(
          source: _source,
          region: const GlobeTileRegion(
            west: -10,
            south: 20,
            east: 10,
            north: 10,
          ),
          minZoom: 0,
          maxZoom: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => GlobeOfflineTilePackPlanner.plan(
          source: _source,
          region: const GlobeTileRegion(
            west: -10,
            south: -10,
            east: 10,
            north: 10,
          ),
          minZoom: 0,
          maxZoom: 0,
          estimatedBytesPerTile: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('GlobeOfflineTilePackManifest', () {
    test('preserves provider attribution, scheme, and canonical tile list', () {
      final plan = GlobeOfflineTilePackPlanner.plan(
        source: const GlobeTileSourceMetadata(
          id: 'tms-source',
          name: 'TMS source',
          attribution: 'Provider attribution',
          license: 'Provider license',
          scheme: GlobeTileScheme.tms,
          minZoom: 0,
          maxZoom: 3,
        ),
        region: const GlobeTileRegion(
          west: -1,
          south: -1,
          east: 1,
          north: 1,
        ),
        minZoom: 1,
        maxZoom: 1,
        estimatedBytesPerTile: 100,
      );
      final createdAt = DateTime.utc(2026, 12, 25);
      final manifest = plan.createManifest(
        packId: 'city-pack',
        createdAt: createdAt,
      );

      expect(manifest.packId, 'city-pack');
      expect(manifest.sourceId, 'tms-source');
      expect(manifest.attribution, 'Provider attribution');
      expect(manifest.license, 'Provider license');
      expect(manifest.scheme, GlobeTileScheme.tms);
      expect(manifest.tiles, plan.tiles);
      expect(manifest.estimatedBytes, plan.estimatedBytes);
      expect(manifest.createdAt, createdAt);
    });

    test('rejects invalid identity and tiles outside zoom range', () {
      expect(
        () => GlobeOfflineTilePackManifest(
          packId: ' ',
          sourceId: 'source',
          sourceName: 'Source',
          attribution: 'Attribution',
          region: const GlobeTileRegion(
            west: -1,
            south: -1,
            east: 1,
            north: 1,
          ),
          minZoom: 1,
          maxZoom: 1,
          tiles: const [],
          createdAt: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
      expect(
        () => GlobeOfflineTilePackManifest(
          packId: 'pack',
          sourceId: 'source',
          sourceName: 'Source',
          attribution: 'Attribution',
          region: const GlobeTileRegion(
            west: -1,
            south: -1,
            east: 1,
            north: 1,
          ),
          minZoom: 1,
          maxZoom: 1,
          tiles: const [GlobeTileCoordinate(zoom: 2, x: 0, y: 0)],
          createdAt: DateTime.utc(2026),
        ),
        throwsArgumentError,
      );
    });
  });
}
