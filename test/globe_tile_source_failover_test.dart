import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _FakeSource implements GlobeRasterTileSource {
  _FakeSource({required this.metadata, this.bytes, this.error});
  @override
  final GlobeTileSourceMetadata metadata;
  final Uint8List? bytes;
  final Object? error;
  final requests = <GlobeTileRequest>[];
  int calls = 0;

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async {
    calls++;
    requests.add(request);
    if (error != null) throw error!;
    return bytes == null ? null : Uint8List.fromList(bytes!);
  }
}

void main() {
  const coordinate = GlobeTileCoordinate(zoom: 2, x: 1, y: 1);
  group('GlobeFailoverRasterTileSource', () {
    test('uses primary when it succeeds', () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: 'Primary attribution',
        ),
        bytes: Uint8List.fromList([1, 2]),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: 'Fallback attribution',
        ),
        bytes: Uint8List.fromList([3]),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [primary, fallback]);
      final result = await pool.loadTile(
        const GlobeTileRequest(coordinate: coordinate, sourceY: 1),
      );
      expect(result, orderedEquals([1, 2]));
      expect(primary.calls, 1);
      expect(fallback.calls, 0);
      expect(pool.lastSuccessfulSourceId, 'primary');
    });

    test('converts canonical XYZ y for a TMS fallback after provider error',
        () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: 'Primary attribution',
        ),
        error: StateError('provider unavailable'),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: 'Fallback attribution',
          scheme: GlobeTileScheme.tms,
        ),
        bytes: Uint8List.fromList([9]),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [primary, fallback]);
      final result = await pool.loadTile(
        const GlobeTileRequest(coordinate: coordinate, sourceY: 1),
      );
      expect(result, orderedEquals([9]));
      expect(fallback.requests.single.sourceY, 2);
      expect(pool.lastSuccessfulSourceId, 'fallback');
    });

    test('does not fail over when predicate classifies error as permanent',
        () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: 'Primary attribution',
        ),
        error: StateError('forbidden'),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: 'Fallback attribution',
        ),
        bytes: Uint8List.fromList([9]),
      );
      final pool = GlobeFailoverRasterTileSource(
        sources: [primary, fallback],
        shouldFailover: (_, error) => !error.toString().contains('forbidden'),
      );
      await expectLater(
        pool.loadTile(const GlobeTileRequest(
          coordinate: coordinate, sourceY: 1,
        )),
        throwsA(isA<StateError>()),
      );
      expect(fallback.calls, 0);
    });

    test('aggregates failures from all eligible providers', () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: 'Primary',
        ),
        error: StateError('primary down'),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: 'Fallback',
        ),
        error: StateError('fallback down'),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [primary, fallback]);
      await expectLater(
        pool.loadTile(const GlobeTileRequest(
          coordinate: coordinate, sourceY: 1,
        )),
        throwsA(isA<GlobeTileSourceFailoverException>().having(
          (error) => error.failures.length, 'failure count', 2,
        )),
      );
    });

    test('preserves all provider attribution and license notices', () {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: '© Primary',
          license: 'Primary terms',
        ),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: '© Fallback',
          license: 'Fallback terms',
        ),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [primary, fallback]);
      expect(pool.metadata.attribution, contains('© Primary'));
      expect(pool.metadata.attribution, contains('© Fallback'));
      expect(pool.metadata.license, contains('Primary terms'));
      expect(pool.metadata.license, contains('Fallback terms'));
      expect(pool.attributions.map((item) => item.sourceId),
          ['primary', 'fallback']);
    });

    test('skips unsupported zooms and rejects incompatible tile sizes',
        () async {
      final lowZoom = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'low', name: 'Low zoom', attribution: 'Low',
          minZoom: 0, maxZoom: 1,
        ),
      );
      final highZoom = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'high', name: 'High zoom', attribution: 'High',
          minZoom: 2, maxZoom: 4, scheme: GlobeTileScheme.tms,
        ),
        bytes: Uint8List.fromList([7]),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [lowZoom, highZoom]);
      expect(
        await pool.loadTile(const GlobeTileRequest(
          coordinate: coordinate, sourceY: 1,
        )),
        orderedEquals([7]),
      );
      expect(lowZoom.calls, 0);
      expect(highZoom.requests.single.sourceY, 2);

      final wrongSize = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'wrong-size', name: 'Wrong size', attribution: 'Wrong size',
          tileSize: 512,
        ),
      );
      expect(
        () => GlobeFailoverRasterTileSource(sources: [highZoom, wrongSize]),
        throwsArgumentError,
      );
    });

    test('returns null when every eligible provider reports no tile',
        () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: 'Primary',
        ),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: 'Fallback',
        ),
      );
      final pool = GlobeFailoverRasterTileSource(sources: [primary, fallback]);
      expect(
        await pool.loadTile(const GlobeTileRequest(
          coordinate: coordinate, sourceY: 1,
        )),
        isNull,
      );
      expect(primary.calls, 1);
      expect(fallback.calls, 1);
    });

    test('repository caches the actual fallback provider provenance', () async {
      final primary = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'primary', name: 'Primary', attribution: '© Primary',
          license: 'Primary license',
        ),
        error: StateError('primary unavailable'),
      );
      final fallback = _FakeSource(
        metadata: const GlobeTileSourceMetadata(
          id: 'fallback', name: 'Fallback', attribution: '© Fallback',
          license: 'Fallback license',
        ),
        bytes: Uint8List.fromList([4, 5, 6]),
      );
      final pool = GlobeFailoverRasterTileSource(
        sources: [primary, fallback],
      );
      final cache = GlobeMemoryTileCache();
      final repository = GlobeTileRepository(source: pool, cache: cache);

      final first = await repository.getTileWithProvenance(coordinate);
      expect(first?.bytes, orderedEquals([4, 5, 6]));
      expect(first?.provenance?.sourceId, 'fallback');
      expect(first?.provenance?.attribution, '© Fallback');
      expect(first?.provenance?.license, 'Fallback license');

      final cached = await repository.getTileWithProvenance(coordinate);
      expect(cached?.provenance?.sourceId, 'fallback');
      expect(cached?.provenance?.sourceName, 'Fallback');
      expect(primary.calls, 1);
      expect(fallback.calls, 1);
    });
  });
}
