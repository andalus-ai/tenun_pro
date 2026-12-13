import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';

void main() {
  testWidgets('bar race renders buffered transitions across changing category sets', (
    tester,
  ) async {
    final config = BarRaceChartConfig(
      frames: [
        BarRaceFrame(
          label: '2024',
          values: {'Alpha': 120, 'Beta': 90, 'Gamma': 60},
        ),
        BarRaceFrame(
          label: '2025',
          values: {'Alpha': 80, 'Beta': 140, 'Delta': 110},
        ),
      ],
      frameDuration: 300,
      autoPlay: true,
      loop: true,
      showControls: false,
      maxBars: 3,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 640,
            height: 360,
            child: BarRaceChartWidget(config: config),
          ),
        ),
      ),
    );
    expect(find.byType(BarRaceChartWidget), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 240));
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 180));
    expect(find.byType(BarRaceChartWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bar race handles empty and zero-visible-bar configurations', (
    tester,
  ) async {
    for (final config in [
      BarRaceChartConfig(
        frames: const [],
        autoPlay: false,
        showControls: false,
      ),
      BarRaceChartConfig(
        frames: const [
          BarRaceFrame(label: 'empty', values: {}),
        ],
        autoPlay: false,
        showControls: false,
        maxBars: 0,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 480,
              height: 280,
              child: BarRaceChartWidget(config: config),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}
