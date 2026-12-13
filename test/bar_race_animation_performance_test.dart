import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';

void main() {
  testWidgets('bar race honors reduced motion without autoplay or tickers', (
    tester,
  ) async {
    final config = BarRaceChartConfig(
      frames: const [
        BarRaceFrame(label: '2024', values: {'Alpha': 10}),
        BarRaceFrame(label: '2025', values: {'Alpha': 20}),
      ],
      frameDuration: 200,
      autoPlay: true,
      loop: true,
      showControls: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SizedBox(
              width: 640,
              height: 360,
              child: BarRaceChartWidget(config: config),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Frame: 2024'), findsOneWidget);
    final playButton = tester.widget<IconButton>(
      find.byTooltip('Play race'),
    );
    expect(playButton.onPressed, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Frame: 2024'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bar race pauses autoplay while its TickerMode is disabled', (
    tester,
  ) async {
    final config = BarRaceChartConfig(
      frames: const [
        BarRaceFrame(label: '2024', values: {'Alpha': 10}),
        BarRaceFrame(label: '2025', values: {'Alpha': 20}),
      ],
      frameDuration: 200,
      autoPlay: true,
      showControls: false,
    );

    Widget buildChart(bool tickerEnabled) => MaterialApp(
      home: TickerMode(
        enabled: tickerEnabled,
        child: Scaffold(
          body: SizedBox(
            width: 640,
            height: 360,
            child: BarRaceChartWidget(config: config),
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildChart(false));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);

    // The disabled subtree has not advanced; enabling it resumes the timer.
    await tester.pumpWidget(buildChart(true));
    await tester.pump(const Duration(milliseconds: 210));
    expect(find.text('Frame: 2025'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bar race manual navigation is immediate under reduced motion', (
    tester,
  ) async {
    final config = BarRaceChartConfig(
      frames: const [
        BarRaceFrame(label: '2024', values: {'Alpha': 10}),
        BarRaceFrame(label: '2025', values: {'Alpha': 20}),
      ],
      autoPlay: true,
      showControls: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SizedBox(
              width: 640,
              height: 360,
              child: BarRaceChartWidget(config: config),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Next frame'));
    await tester.pump();
    expect(find.text('Frame: 2025'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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

    // The frame timer triggers a discrete state update, then the tween runs.
    await tester.pump(const Duration(milliseconds: 310));
    expect(tester.takeException(), isNull);

    final chartPaint = find.descendant(
      of: find.byType(BarRaceChartWidget),
      matching: find.byType(CustomPaint),
    );
    final transitionPainter =
        tester.widget<CustomPaint>(chartPaint).painter;

    await tester.pump(const Duration(milliseconds: 80));
    final painterDuringTick =
        tester.widget<CustomPaint>(chartPaint).painter;
    expect(identical(transitionPainter, painterDuringTick), isTrue);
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
