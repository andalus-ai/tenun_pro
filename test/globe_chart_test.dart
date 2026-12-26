import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

void main() {
  group('Globe chart camera', () {
    test('camera copyWith preserves and updates independent axes', () {
      const camera = GlobeCamera(
        latitude: -6,
        longitude: 107,
        tilt: 18,
        roll: 4,
        zoom: 1.4,
        perspective: .2,
      );
      final next = camera.copyWith(zoom: 2);

      expect(next.latitude, -6);
      expect(next.longitude, 107);
      expect(next.tilt, 18);
      expect(next.roll, 4);
      expect(next.zoom, 2);
      expect(next.perspective, .2);
    });

    testWidgets('renders configured tilt, roll, zoom and perspective', (tester) async {
      final config = GlobeChartConfig(
        initialLatitude: -6,
        initialLongitude: 107,
        initialTilt: 18,
        initialRoll: 4,
        initialZoom: 1.25,
        perspective: .2,
        layers: const [GlobeGraticuleLayer()],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: GlobeChartWidget(config: config),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(GlobeChartWidget), const Offset(24, 8));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Globe chart layers', () {
    test('orders layers by z-index without mutating caller list', () {
      final points = GlobePointLayer(
        id: 'points',
        points: const [],
        zIndex: 40,
      );
      final grid = const GlobeGraticuleLayer(zIndex: 10);
      final input = <GlobeLayer>[points, grid];

      final config = GlobeChartConfig(layers: input);

      expect(config.layers, [grid, points]);
      expect(input, [points, grid]);
    });

    testWidgets('renders the globe and supports drag rotation', (tester) async {
      final config = GlobeChartConfig(
        layers: [
          const GlobeGraticuleLayer(),
          GlobePointLayer(
            id: 'cities',
            points: const [
              GlobePoint(
                id: 'jakarta',
                coordinate: GlobeCoordinate(latitude: -6.2, longitude: 106.8),
                label: 'Jakarta',
              ),
            ],
          ),
          GlobeArcLayer(
            id: 'routes',
            arcs: const [
              GlobeArc(
                id: 'route-1',
                from: GlobeCoordinate(latitude: -6.2, longitude: 106.8),
                to: GlobeCoordinate(latitude: 35.6, longitude: 139.7),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 420,
              child: GlobeChartWidget(config: config),
            ),
          ),
        ),
      );

      expect(find.byType(GlobeChartWidget), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      await tester.drag(find.byType(GlobeChartWidget), const Offset(40, 12));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    test('accepts custom canvas layers', () {
      final custom = GlobeCustomLayer(
        id: 'custom-overlay',
        painter: (canvas, size, project) {
          final point = project(
            const GlobeCoordinate(latitude: 0, longitude: 0),
          );
          if (point.isVisible) {
            canvas.drawCircle(point.position, 2, Paint());
          }
        },
      );

      final config = GlobeChartConfig(layers: [custom]);
      expect(config.layers.single, same(custom));
    });

    test('supports independently hidden layers', () {
      final config = GlobeChartConfig(
        layers: [
          const GlobeGraticuleLayer(visible: false),
          GlobePointLayer(id: 'markers', points: const []),
        ],
      );

      expect(config.layers.first.visible, isFalse);
      expect(config.layers.last.visible, isTrue);
    });
  });
}
