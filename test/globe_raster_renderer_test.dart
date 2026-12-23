import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _RasterSource implements GlobeRasterTileSource {
  @override
  final metadata = const GlobeTileSourceMetadata(
    id: 'mesh-test',
    name: 'Mesh test',
    attribution: 'Test attribution',
    minZoom: 0,
    maxZoom: 2,
  );

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async =>
      Uint8List.fromList([request.coordinate.zoom, request.coordinate.x, request.coordinate.y]);
}

class _RasterDecoder implements GlobeRasterImageDecoder {
  @override
  Future<ui.Image?> decode(Uint8List bytes) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(16, 16);
    picture.dispose();
    return image;
  }
}

Future<GlobeRasterImageCache> _createCache() async {
  return GlobeRasterImageCache(
    repository: GlobeTileRepository(source: _RasterSource()),
    decoder: _RasterDecoder(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GlobeRasterTileMeshBuilder', () {
    test('builds two curved triangles per fully visible grid cell', () async {
      final cache = await _createCache();
      const tile = GlobeTileCoordinate(zoom: 1, x: 1, y: 0);
      final lease = (await cache.acquire(tile))!;
      final mesh = GlobeRasterTileMeshBuilder.build(
        tile: tile,
        lease: lease,
        subdivisions: 4,
        project: (coordinate) => GlobeProjectedPoint(
          position: ui.Offset(coordinate.longitude, coordinate.latitude),
          isVisible: true,
        ),
      );

      expect(mesh.triangleCount, 32);
      expect(mesh.positions.length, mesh.textureCoordinates.length);
      expect(mesh.textureCoordinates.every((point) =>
          point.dx >= lease.sourceRect.left &&
          point.dx <= lease.sourceRect.right &&
          point.dy >= lease.sourceRect.top &&
          point.dy <= lease.sourceRect.bottom), isTrue);

      lease.release();
      cache.dispose();
    });

    test('clips partial triangles at the visible hemisphere boundary', () async {
      final cache = await _createCache();
      const tile = GlobeTileCoordinate(zoom: 1, x: 0, y: 0);
      final lease = (await cache.acquire(tile))!;
      final mesh = GlobeRasterTileMeshBuilder.build(
        tile: tile,
        lease: lease,
        subdivisions: 8,
        project: (coordinate) => GlobeProjectedPoint(
          position: ui.Offset(coordinate.longitude, coordinate.latitude),
          isVisible: coordinate.longitude >= -90,
        ),
      );

      expect(mesh.triangleCount, greaterThan(0));
      expect(mesh.triangleCount, lessThan(8 * 8 * 2));
      expect(mesh.indices.length % 3, 0);
      expect(mesh.textureCoordinates.every((point) =>
          point.dx >= lease.sourceRect.left - 0.01 &&
          point.dx <= lease.sourceRect.right + 0.01 &&
          point.dy >= lease.sourceRect.top - 0.01 &&
          point.dy <= lease.sourceRect.bottom + 0.01), isTrue);

      lease.release();
      cache.dispose();
    });

    test('rejects a lease for a different requested tile', () async {
      final cache = await _createCache();
      const tile = GlobeTileCoordinate(zoom: 1, x: 1, y: 0);
      final lease = (await cache.acquire(tile))!;

      expect(
        () => GlobeRasterTileMeshBuilder.build(
          tile: const GlobeTileCoordinate(zoom: 1, x: 0, y: 0),
          lease: lease,
          project: (_) => const GlobeProjectedPoint(
            position: ui.Offset.zero,
            isVisible: true,
          ),
        ),
        throwsArgumentError,
      );

      lease.release();
      cache.dispose();
    });
  });
}
