import 'package:flutter_test/flutter_test.dart';
import 'package:tenun/tenun.dart';
import 'package:tenun_pro/tenun_pro_advanced_cartesian.dart' as cartesian;
import 'package:tenun_pro/tenun_pro_advanced_pie_radial.dart' as pie_radial;
import 'package:tenun_pro/tenun_pro_advanced_simple.dart' as simple;
import 'package:tenun_pro/tenun_pro_business_ai_ml.dart' as business;
import 'package:tenun_pro/tenun_pro_enterprise_analytics.dart' as analytics;
import 'package:tenun_pro/tenun_pro_financial.dart' as financial;
import 'package:tenun_pro/tenun_pro_hierarchy_flow.dart' as hierarchy;

void main() {
  test('advanced cartesian entrypoint exposes focused chart families', () {
    final previous = cartesian.ChartRegistry.snapshot();

    try {
      cartesian.ChartRegistry.clear();
      cartesian.registerTenunProAdvancedCartesianCharts(includeCore: false);

      expect(
        cartesian.tenunProAdvancedCartesianChartsBundle.registrations.map(
          (registration) => registration.type,
        ),
        containsAll([
          cartesian.ChartType.bubble,
          cartesian.ChartType.histogram,
        ]),
      );
      expect(
        cartesian.ChartRegistry.isRegistered(cartesian.ChartType.bubble),
        isTrue,
      );
      expect(
        cartesian.ChartRegistry.isRegistered(cartesian.ChartType.line),
        isFalse,
      );
      expect(
        cartesian.tenunProAdvancedCartesianEntrypointProfile.publicEntrypoint,
        'package:tenun_pro/tenun_pro_advanced_cartesian.dart',
      );
      expect(
        cartesian
            .tenunProAdvancedCartesianEntrypointProfile
            .usesUmbrellaEntrypoint,
        isFalse,
      );
    } finally {
      cartesian.ChartRegistry.restore(previous);
    }
  });

  test('advanced pie radial entrypoint exposes focused chart families', () {
    expect(
      pie_radial.tenunProAdvancedPieRadialChartsBundle.registrations.map(
        (registration) => registration.type,
      ),
      containsAll([
        pie_radial.ChartType.halfDonut,
        pie_radial.ChartType.customizedPie,
      ]),
    );
    expect(
      pie_radial.tenunProAdvancedPieRadialEntrypointProfile.publicEntrypoint,
      'package:tenun_pro/tenun_pro_advanced_pie_radial.dart',
    );
    expect(
      pie_radial.tenunProAdvancedPieRadialEntrypointProfile.importStatement,
      "import 'package:tenun_pro/tenun_pro_advanced_pie_radial.dart';",
    );
  });

  test('advanced simple entrypoint exposes widget-only chart families', () {
    const series = simple.SimpleBarcodePlotSeries(
      name: 'Events',
      values: [1, 2, 3],
    );
    const dotSeries = simple.SimpleDotPlotSeries(
      name: 'Score',
      values: [84, 78, 72],
    );
    const beeswarm = simple.SimpleBeeswarmData(
      label: 'Control',
      values: [34, 42, 54],
    );
    const agreement = simple.SimpleBlandAltmanPoint(
      label: 'P1',
      measurementA: 10,
      measurementB: 12,
    );
    const controlPoint = simple.SimpleControlChartPoint(label: 'W1', value: 50);
    const likert = simple.SimpleLikertItem(
      label: 'Ease',
      values: [4, 6, 18, 42, 30],
    );
    const pyramid = simple.SimplePopulationPyramidData(
      label: '18-24',
      leftValue: 42,
      rightValue: 38,
    );
    const waffle = simple.SimpleWaffleChartData(label: 'Completed', value: 42);
    const bump = simple.SimpleBumpSeries(name: 'Search', ranks: [2, 1, 1]);
    const cohort = simple.SimpleCohortRetentionRow(
      label: 'Jan',
      values: [1, .8, .6],
    );
    const marimekko = simple.SimpleMarimekkoSeries(
      name: 'Online',
      values: [32, 24, 18],
    );
    const mosaic = simple.SimpleMosaicPlotCell(
      xLabel: 'SMB',
      yLabel: 'Online',
      value: 32,
    );
    const pictogram = simple.SimplePictogramChartData(
      label: 'Ready',
      value: 36,
    );
    const dotDensity = simple.SimpleDotDensityChartData(
      label: 'Coached',
      value: 9,
    );
    const punchCard = simple.SimplePunchCardCell(
      xLabel: 'Mon',
      yLabel: 'Morning',
      value: 32,
    );
    const tile = simple.SimpleTileMapData(
      label: 'North',
      value: 42,
      row: 0,
      column: 1,
    );
    const upset = simple.SimpleUpsetSet(id: 'a', label: 'A');
    const venn = simple.SimpleVennSet(id: 'a', label: 'A', value: 10);
    const voronoi = simple.SimpleVoronoiSite(label: 'A', x: 1, y: 2);
    const fanPoint = simple.SimpleFanChartPoint(label: 'Q1', value: 100);
    const frequencyBin = simple.SimpleFrequencyPolygonBin(
      start: 0,
      end: 10,
      count: 4,
    );
    const lorenz = simple.SimpleLorenzSeries(name: 'Revenue', values: [1, 2]);
    const range = simple.SimpleRangeChartData(label: 'Plan', min: 10, max: 20);
    const quadrant = simple.SimpleQuadrantPoint(label: 'Risk', x: 1, y: 2);
    const rose = simple.SimpleRoseChartData(label: 'North', value: 42);
    const spiral = simple.SimpleSpiralChartPoint(label: 'W1', value: 10);
    const heatPoint = simple.SimpleContinuousHeatmapPoint(
      label: 'Signal',
      x: 1,
      y: 2,
    );
    const heatBin = simple.SimpleContinuousHeatmapBin(
      xIndex: 0,
      yIndex: 1,
      xStart: 0,
      xEnd: 10,
      yStart: 10,
      yEnd: 20,
      value: 7,
    );
    const smallPanel = simple.SimpleSmallMultiplePanel(
      label: 'North',
      series: [
        SimpleTrendSeries(
          name: 'Revenue',
          points: [SimpleTrendPoint(label: 'Jan', value: 42)],
        ),
      ],
    );
    const ternary = simple.SimpleTernaryPoint(
      label: 'Mix',
      a: 40,
      b: 35,
      c: 25,
    );
    final event = simple.SimpleEventStripEvent(
      date: DateTime(2026, 1, 8),
      label: 'Launch',
    );
    final lane = simple.SimpleEventStripLane(label: 'Release', events: [event]);
    final timeline = simple.SimpleTimelineEvent(
      date: DateTime(2026, 1, 8),
      title: 'Discovery',
    );
    const point = simple.SimpleHexbinPoint(x: 1, y: 2);
    final ternaryShare = simple.SimpleTernaryChart.shareFor(ternary);

    expect(series.name, 'Events');
    expect(series.values, [1, 2, 3]);
    expect(dotSeries.values, [84, 78, 72]);
    expect(beeswarm.label, 'Control');
    expect(agreement.difference, 2);
    expect(controlPoint.value, 50);
    expect(likert.values.length, 5);
    expect(pyramid.rightValue, 38);
    expect(waffle.value, 42);
    expect(bump.ranks.first, 2);
    expect(cohort.values.length, 3);
    expect(marimekko.values.first, 32);
    expect(mosaic.yLabel, 'Online');
    expect(pictogram.value, 36);
    expect(dotDensity.label, 'Coached');
    expect(punchCard.value, 32);
    expect(tile.column, 1);
    expect(upset.label, 'A');
    expect(venn.value, 10);
    expect(voronoi.y, 2);
    expect(fanPoint.value, 100);
    expect(frequencyBin.midpoint, 5);
    expect(lorenz.values.length, 2);
    expect(range.span, 10);
    expect(quadrant.x, 1);
    expect(rose.value, 42);
    expect(spiral.label, 'W1');
    expect(heatPoint.y, 2);
    expect(heatBin.xCenter, 5);
    expect(smallPanel.series.single.points.single.value, 42);
    expect(lane.events.single.label, 'Launch');
    expect(ternaryShare.a, .4);
    expect(timeline.title, 'Discovery');
    expect(point.weight, 1);
    expect(SimpleBarChartStyle.elegant.name, 'elegant');
  });

  test('financial entrypoint exposes and registers financial charts only', () {
    const candle = financial.SimpleCandlestickData(
      label: 'Q1',
      open: 100,
      high: 118,
      low: 96,
      close: 112,
    );
    final previous = financial.ChartRegistry.snapshot();

    try {
      financial.ChartRegistry.clear();
      financial.registerTenunProFinancialCharts(includeCore: false);

      expect(candle.isBullish, isTrue);
      expect(
        financial.tenunProFinancialChartsBundle.registrations.map(
          (registration) => registration.type,
        ),
        contains(financial.ChartType.candlestick),
      );
      expect(
        financial.ChartRegistry.isRegistered(financial.ChartType.candlestick),
        isTrue,
      );
      expect(
        financial.ChartRegistry.isRegistered(financial.ChartType.bar),
        isFalse,
      );
      expect(
        financial.tenunProFinancialEntrypointProfile.entitlement,
        financial.TenunProEntitlement.financial,
      );
      expect(
        financial.tenunProFinancialEntrypointProfile.chartTypes,
        contains(financial.ChartType.candlestick),
      );
    } finally {
      financial.ChartRegistry.restore(previous);
    }
  });

  test('enterprise analytics entrypoint exposes analytics chart families', () {
    const cell = analytics.SimpleHeatmapCell(
      xLabel: 'Mon',
      yLabel: 'Risk',
      value: 42,
    );

    expect(cell.value, 42);
    expect(
      analytics.tenunProEnterpriseAnalyticsChartsBundle.registrations.map(
        (registration) => registration.type,
      ),
      containsAll([
        analytics.ChartType.heatmap,
        analytics.ChartType.calendar,
        analytics.ChartType.boxPlot,
        analytics.ChartType.violin,
      ]),
    );
    expect(
      analytics.tenunProEnterpriseAnalyticsEntrypointProfile.entitlement,
      analytics.TenunProEntitlement.enterpriseAnalytics,
    );
  });

  test('hierarchy flow entrypoint exposes hierarchy and flow families', () {
    const treemap = hierarchy.SimpleTreemapData(label: 'Portfolio', value: 10);
    const sankey = hierarchy.SimpleSankeyNode(id: 'lead', label: 'Lead');

    expect(treemap.value, 10);
    expect(sankey.label, 'Lead');
    expect(
      hierarchy.tenunProHierarchyFlowGraphChartsBundle.registrations.map(
        (registration) => registration.type,
      ),
      containsAll([
        hierarchy.ChartType.treemap,
        hierarchy.ChartType.sankey,
        hierarchy.ChartType.network,
      ]),
    );
    expect(
      hierarchy.tenunProHierarchyFlowGraphEntrypointProfile.publicEntrypoint,
      'package:tenun_pro/tenun_pro_hierarchy_flow.dart',
    );
  });

  test('business AI ML entrypoint exposes commercial analytics families', () {
    expect(
      business.tenunProBusinessAiMlChartsBundle.registrations.map(
        (registration) => registration.type,
      ),
      containsAll([
        business.ChartType.pareto,
        business.ChartType.indicator,
        business.ChartType.confusionMatrix,
        business.ChartType.rocCurve,
      ]),
    );
    expect(
      business.tenunProBusinessAiMlEntrypointProfile.toJson(),
      containsPair('entitlement', 'businessAiMl'),
    );
  });
}
