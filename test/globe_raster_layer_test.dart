import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _WidgetTileSource implements GlobeRasterTileSource {
  @override
  final metadata = const GlobeTileSourceMetadata(
    id: 'widget-test',
    name: 'Widget test tiles',
    attribution: 'Test attribution',
    minZoom: 0,
    maxZoom: 3,
  );

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async =>
      Uint8List.fromList([request.coordinate.zoom, request.coordinate.x, request.coordinate.y]);

  testWidgets('shared camera keeps raster and interactive globe synchronized', (tester) async {
    final cache = GlobeRasterImageCache(
      repository: GlobeTileRepository(source: _WidgetTileSource()),
      decoder: _WidgetTileDecoder(),
    );
    final controller = GlobeCameraController(
      const GlobeCamera(latitude: 0, longitude: 0),
    );

    await tester.binding.setSurfaceSize(const Size(400, 400));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlobeRasterTileLayer(
            cameraController: controller,
            cache: cache,
            maxTiles: 4,
            child: GlobeChartWidget(
              cameraController: controller,
              config: GlobeChartConfig(
                showBackground: false,
                showOcean: false,
                allowRotation: true,
                layers: const [GlobeGraticuleLayer()],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(find.byType(GlobeChartWidget), const Offset(50, 0));
    await tester.pump();

    expect(controller.camera.longitude, isNot(0));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    cache.dispose();
    controller.dispose();
    await tester.binding.setSurfaceSize(null);
  });

}

class _WidgetTileDecoder implements GlobeRasterImageDecoder {
  @override
  Future<ui.Image?> decode(Uint8List bytes) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(
      const ui.Color(0xFF285A78),
      ui.BlendMode.src,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 32);
    picture.dispose();
    return image;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'loads raster tiles progressively and keeps vector child composable',
    (tester) async {
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(source: _WidgetTileSource()),
        decoder: _WidgetTileDecoder(),
        maxEntries: 16,
      );

      await tester.binding.setSurfaceSize(const Size(420, 420));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlobeRasterTileLayer(
              camera: const GlobeCamera(latitude: 0, longitude: 0),
              cache: cache,
              maxTiles: 8,
              subdivisions: 6,
              child: const Center(child: Text('Vector overlay')),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      expect(find.text('Vector overlay'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      cache.dispose();
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets('stale camera requests do not break widget disposal', (tester) async {
    final cache = GlobeRasterImageCache(
      repository: GlobeTileRepository(source: _WidgetTileSource()),
      decoder: _WidgetTileDecoder(),
    );

    await tester.binding.setSurfaceSize(const Size(360, 360));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlobeRasterTileLayer(
            camera: const GlobeCamera(latitude: 0, longitude: 0),
            cache: cache,
            maxTiles: 16,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlobeRasterTileLayer(
            camera: const GlobeCamera(latitude: 20, longitude: 130, zoom: 1.4),
            cache: cache,
            maxTiles: 16,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(tester.takeException(), isNull);
    cache.dispose();
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
    'shared camera keeps raster and interactive globe synchronized',
    (tester) async {
      final cache = GlobeRasterImageCache(
        repository: GlobeTileRepository(source: _WidgetTileSource()),
        decoder: _WidgetTileDecoder(),
      );
      final controller = GlobeCameraController(
        const GlobeCamera(latitude: 0, longitude: 0),
      );

      await tester.binding.setSurfaceSize(const Size(400, 400));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlobeRasterTileLayer(
              cameraController: controller,
              cache: cache,
              maxTiles: 4,
              child: GlobeChartWidget(
                cameraController: controller,
                config: GlobeChartConfig(
                  showBackground: false,
                  showOcean: false,
                  allowRotation: true,
                  layers: const [GlobeGraticuleLayer()],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.drag(
        find.byType(GlobeChartWidget),
        const Offset(50, 0),
      );
      await tester.pump();

      expect(controller.camera.longitude, isNot(0));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      cache.dispose();
      controller.dispose();
      await tester.binding.setSurfaceSize(null);
    },
  );
}
