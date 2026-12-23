import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _Source implements GlobeRasterTileSource {
  _Source({required this.availableZooms});

  final Set<int> availableZooms;
  @override
  final metadata = const GlobeTileSourceMetadata(
    id: 'raster-test',
    name: 'Raster test',
    attribution: 'Test attribution',
    minZoom: 0,
    maxZoom: 4,
  );

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async {
    if (!availableZooms.contains(request.coordinate.zoom)) return null;
    return Uint8List.fromList([request.coordinate.zoom, 1, 2]);
  }
}

class _Decoder implements GlobeRasterImageDecoder {
  int calls = 0;

  @override
  Future<ui.Image?> decode(Uint8List bytes) async {
    calls++;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(
      const ui.Color(0xFF336699),
      ui.BlendMode.src,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(4, 4);
    picture.dispose();
    return image;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GlobeRasterImageCache', () {
    test('coalesces decoding and returns a releasable image lease', () async {
      final decoder = _Decoder();
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(source: _Source(availableZooms: {2})),
        decoder: decoder,
      );
      const tile = GlobeTileCoordinate(zoom: 2, x: 1, y: 1);

      final leases = await Future.wait([
        cache.acquire(tile),
        cache.acquire(tile),
      ]);

      expect(decoder.calls, 1);
      expect(leases.every((lease) => lease != null), isTrue);
      expect(cache.length, 1);
      expect(leases.first!.image.width, 4);
      leases[0]!.release();
      leases[1]!.release();
      cache.dispose();
      expect(cache.isDisposed, isTrue);
    });

    test('uses an ancestor tile and returns the correct child source rect',
        () async {
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(source: _Source(availableZooms: {0})),
        decoder: _Decoder(),
      );
      const requested = GlobeTileCoordinate(zoom: 2, x: 3, y: 2);

      final lease = await cache.acquire(requested);

      expect(lease, isNotNull);
      expect(lease!.resolvedTile, const GlobeTileCoordinate(zoom: 0, x: 0, y: 0));
      expect(lease.zoomDelta, 2);
      expect(lease.sourceRect.left, 3);
      expect(lease.sourceRect.top, 2);
      expect(lease.sourceRect.width, 1);
      expect(lease.sourceRect.height, 1);
      lease.release();
      cache.dispose();
    });

    test('keeps leased images alive and evicts least-recently-used entries',
        () async {
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(
          source: _Source(availableZooms: {0, 1}),
        ),
        decoder: _Decoder(),
        maxEntries: 1,
      );
      final first = await cache.acquire(
        const GlobeTileCoordinate(zoom: 0, x: 0, y: 0),
      );
      final second = await cache.acquire(
        const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
      );

      expect(first!.image.width, 4);
      expect(second!.image.width, 4);
      expect(cache.length, 2); // Both are pinned; temporary overflow is safe.

      first.release();
      expect(cache.length, 1);
      second.release();
      cache.dispose();
    });

    test('rejects use after disposal', () async {
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(source: _Source(availableZooms: {0})),
        decoder: _Decoder(),
      )..dispose();

      await expectLater(
        cache.acquire(const GlobeTileCoordinate(zoom: 0, x: 0, y: 0)),
        throwsStateError,
      );
    });
  });
}
