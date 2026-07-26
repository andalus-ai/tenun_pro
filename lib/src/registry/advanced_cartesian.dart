import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../charts/advanced_cartesian/bar.dart' as bar;
import '../charts/advanced_cartesian/bubble/bubble_config.dart';
import '../charts/advanced_cartesian/combo.dart' as combo;
import '../charts/advanced_cartesian/comparison.dart' as comparison;
import '../charts/advanced_cartesian/line_area/area_time_axis_chart.dart';
import '../charts/advanced_cartesian/line_area/large_scale_area_chart.dart';
import '../charts/advanced_cartesian/line_area/line_area_variants.dart' as line;
import '../charts/advanced_cartesian/line_area/line_style_item_chart.dart';
import '../charts/advanced_cartesian/line_area/multi_x_axes_chart.dart';
import '../charts/advanced_cartesian/statistical.dart' as statistical;

const Set<ChartType> tenunProAdvancedCartesianTypes = {
  ChartType.bubble,
  ChartType.combo,
  ChartType.histogram,
  ChartType.lollipop,
  ChartType.ridgeline,
  ChartType.strip,
  ChartType.errorBar,
  ChartType.barBackground,
  ChartType.barRace,
  ChartType.barGradient,
  ChartType.barLabelRotation,
  ChartType.barRounded,
  ChartType.barNormalized,
  ChartType.negativeBar,
  ChartType.barBrush,
  ChartType.rainfall,
  ChartType.areaPieces,
  ChartType.lineGradient,
  ChartType.lineConfidenceBand,
  ChartType.lineMarkline,
  ChartType.logAxis,
  ChartType.functionPlot,
  ChartType.dynamicTimeSeries,
  ChartType.intradayLine,
  ChartType.lineClickAdd,
  ChartType.multiXAxes,
  ChartType.lineStyleItem,
  ChartType.largeScaleArea,
  ChartType.areaTimeAxis,
  ChartType.slope,
  ChartType.dumbbell,
  ChartType.areaBump,
};

final tenunProBubbleRegistration = ChartRegistration(
  type: ChartType.bubble,
  typeString: 'bubble',
  fromJson: BubbleChartConfig.fromJson,
  description: 'Bubble chart',
  tags: const ['cartesian', 'scatter', 'pro'],
);

final tenunProComboRegistration = ChartRegistration(
  type: ChartType.combo,
  typeString: 'combo',
  aliases: const ['mixed'],
  fromJson: combo.ComboChartConfig.fromJson,
  description: 'Combo chart (bar + line)',
  tags: const ['cartesian', 'comparison', 'pro'],
);

final tenunProHistogramRegistration = ChartRegistration(
  type: ChartType.histogram,
  typeString: 'histogram',
  fromJson: statistical.HistogramChartConfig.fromJson,
  description: 'Histogram chart',
  tags: const ['cartesian', 'statistical', 'pro'],
);

final tenunProLollipopRegistration = ChartRegistration(
  type: ChartType.lollipop,
  typeString: 'lollipop',
  fromJson: statistical.LollipopChartConfig.fromJson,
  description: 'Lollipop chart',
  tags: const ['cartesian', 'comparison', 'pro'],
);

final tenunProRidgelineRegistration = ChartRegistration(
  type: ChartType.ridgeline,
  typeString: 'ridgeline',
  aliases: const ['ridge'],
  fromJson: statistical.RidgelineChartConfig.fromJson,
  description: 'Ridgeline chart',
  tags: const ['cartesian', 'statistical', 'pro'],
);

final tenunProStripRegistration = ChartRegistration(
  type: ChartType.strip,
  typeString: 'strip',
  aliases: const ['dotplot'],
  fromJson: statistical.StripChartConfig.fromJson,
  description: 'Strip chart',
  tags: const ['cartesian', 'statistical', 'pro'],
);

final tenunProErrorBarRegistration = ChartRegistration(
  type: ChartType.errorBar,
  typeString: 'errorbar',
  aliases: const ['error_bar'],
  fromJson: statistical.ErrorBarChartConfig.fromJson,
  description: 'Error bar chart',
  tags: const ['cartesian', 'statistical', 'pro'],
);

final tenunProBarBackgroundRegistration = ChartRegistration(
  type: ChartType.barBackground,
  typeString: 'barbackground',
  aliases: const ['barwithbackground', 'bartrack'],
  fromJson: bar.BarBackgroundChartConfig.fromJson,
  description: 'Bar chart with background track',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProBarRaceRegistration = ChartRegistration(
  type: ChartType.barRace,
  typeString: 'barrace',
  aliases: const ['racing', 'baranimation'],
  fromJson: bar.BarRaceChartConfig.fromJson,
  description: 'Animated bar race chart',
  tags: const ['cartesian', 'bar', 'animated', 'pro'],
);

final tenunProBarGradientRegistration = ChartRegistration(
  type: ChartType.barGradient,
  typeString: 'bargradient',
  aliases: const ['gradientbar'],
  fromJson: bar.BarGradientChartConfig.fromJson,
  description: 'Gradient bar chart',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProBarLabelRotationRegistration = ChartRegistration(
  type: ChartType.barLabelRotation,
  typeString: 'barlabelrotation',
  aliases: const ['rotatedlabels'],
  fromJson: bar.BarLabelRotationConfig.fromJson,
  description: 'Bar chart with rotated labels',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProBarRoundedRegistration = ChartRegistration(
  type: ChartType.barRounded,
  typeString: 'barrounded',
  aliases: const ['roundedstacked'],
  fromJson: bar.BarRoundedStackedConfig.fromJson,
  description: 'Rounded stacked bar chart',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProBarNormalizedRegistration = ChartRegistration(
  type: ChartType.barNormalized,
  typeString: 'barnormalized',
  aliases: const ['bar100', 'percentstacked'],
  fromJson: bar.BarNormalizedConfig.fromJson,
  description: '100% normalized stacked bar chart',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProNegativeBarRegistration = ChartRegistration(
  type: ChartType.negativeBar,
  typeString: 'negativebar',
  aliases: const ['divergingbar'],
  fromJson: bar.NegativeBarConfig.fromJson,
  description: 'Negative/positive diverging bar chart',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProBarBrushRegistration = ChartRegistration(
  type: ChartType.barBrush,
  typeString: 'barbrush',
  aliases: const ['brushbar'],
  fromJson: bar.BarBrushConfig.fromJson,
  description: 'Bar chart with brush selection',
  tags: const ['cartesian', 'bar', 'interactive', 'pro'],
);

final tenunProRainfallRegistration = ChartRegistration(
  type: ChartType.rainfall,
  typeString: 'rainfall',
  aliases: const ['precipitation'],
  fromJson: bar.RainfallChartConfig.fromJson,
  description: 'Rainfall chart',
  tags: const ['cartesian', 'bar', 'pro'],
);

final tenunProAreaPiecesRegistration = ChartRegistration(
  type: ChartType.areaPieces,
  typeString: 'areapieces',
  aliases: const ['thresholdarea'],
  fromJson: line.AreaPiecesChartConfig.fromJson,
  description: 'Threshold-based area pieces chart',
  tags: const ['cartesian', 'area', 'pro'],
);

final tenunProLineGradientRegistration = ChartRegistration(
  type: ChartType.lineGradient,
  typeString: 'linegradient',
  aliases: const ['gradientline'],
  fromJson: line.LineGradientChartConfig.fromJson,
  description: 'Gradient line chart',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProLineConfidenceBandRegistration = ChartRegistration(
  type: ChartType.lineConfidenceBand,
  typeString: 'lineconfidenceband',
  aliases: const ['confidenceband', 'errorband'],
  fromJson: line.LineConfidenceBandConfig.fromJson,
  description: 'Line chart with confidence band',
  tags: const ['cartesian', 'line', 'statistical', 'pro'],
);

final tenunProLineMarklineRegistration = ChartRegistration(
  type: ChartType.lineMarkline,
  typeString: 'linemarkline',
  aliases: const ['markline', 'referenceline'],
  fromJson: line.LineMarklineConfig.fromJson,
  description: 'Line chart with reference mark lines',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProLogAxisRegistration = ChartRegistration(
  type: ChartType.logAxis,
  typeString: 'logaxis',
  aliases: const ['logarithmic'],
  fromJson: line.LogAxisChartConfig.fromJson,
  description: 'Logarithmic axis line chart',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProFunctionPlotRegistration = ChartRegistration(
  type: ChartType.functionPlot,
  typeString: 'functionplot',
  aliases: const ['function'],
  fromJson: line.FunctionPlotConfig.fromJson,
  description: 'Function plot chart',
  tags: const ['cartesian', 'math', 'pro'],
);

final tenunProDynamicTimeSeriesRegistration = ChartRegistration(
  type: ChartType.dynamicTimeSeries,
  typeString: 'dynamictimeseries',
  aliases: const ['livechart', 'realtime'],
  fromJson: line.DynamicTimeSeriesConfig.fromJson,
  description: 'Dynamic time series chart',
  tags: const ['cartesian', 'line', 'realtime', 'pro'],
);

final tenunProIntradayLineRegistration = ChartRegistration(
  type: ChartType.intradayLine,
  typeString: 'intradayline',
  aliases: const ['intraday'],
  fromJson: line.IntradayLineConfig.fromJson,
  description: 'Intraday line chart',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProLineClickAddRegistration = ChartRegistration(
  type: ChartType.lineClickAdd,
  typeString: 'lineclickadd',
  aliases: const ['clicktoadd'],
  fromJson: line.LineClickAddConfig.fromJson,
  description: 'Interactive click-to-add line chart',
  tags: const ['cartesian', 'line', 'interactive', 'pro'],
);

final tenunProMultiXAxesRegistration = ChartRegistration(
  type: ChartType.multiXAxes,
  typeString: 'multixaxes',
  aliases: const ['dualxaxis', 'dualaxes'],
  fromJson: MultiXAxesChartConfig.fromJson,
  description: 'Multi X-axes chart',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProLineStyleItemRegistration = ChartRegistration(
  type: ChartType.lineStyleItem,
  typeString: 'lineStyleItem',
  aliases: const ['styledline'],
  fromJson: LineStyleItemConfig.fromJson,
  description: 'Line style item chart',
  tags: const ['cartesian', 'line', 'pro'],
);

final tenunProLargeScaleAreaRegistration = ChartRegistration(
  type: ChartType.largeScaleArea,
  typeString: 'largescalearea',
  aliases: const ['bigdata'],
  fromJson: LargeScaleAreaConfig.fromJson,
  description: 'Large-scale area chart',
  tags: const ['cartesian', 'area', 'pro'],
);

final tenunProAreaTimeAxisRegistration = ChartRegistration(
  type: ChartType.areaTimeAxis,
  typeString: 'areatimeaxis',
  aliases: const ['timearea'],
  fromJson: AreaTimeAxisConfig.fromJson,
  description: 'Area chart with time axis',
  tags: const ['cartesian', 'area', 'pro'],
);

final tenunProSlopeRegistration = ChartRegistration(
  type: ChartType.slope,
  typeString: 'slope',
  aliases: const ['slopegraph'],
  fromJson: comparison.SlopeChartConfig.fromJson,
  description: 'Slope chart',
  tags: const ['cartesian', 'comparison', 'pro'],
);

final tenunProDumbbellRegistration = ChartRegistration(
  type: ChartType.dumbbell,
  typeString: 'dumbbell',
  aliases: const ['dotrange'],
  fromJson: comparison.DumbbellChartConfig.fromJson,
  description: 'Dumbbell chart',
  tags: const ['cartesian', 'comparison', 'pro'],
);

final tenunProAreaBumpRegistration = ChartRegistration(
  type: ChartType.areaBump,
  typeString: 'areabump',
  aliases: const ['bump'],
  fromJson: comparison.AreaBumpChartConfig.fromJson,
  description: 'Area bump ranking chart',
  tags: const ['cartesian', 'ranking', 'pro'],
);

final tenunProAdvancedCartesianChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProBubbleRegistration,
      tenunProComboRegistration,
      tenunProHistogramRegistration,
      tenunProLollipopRegistration,
      tenunProRidgelineRegistration,
      tenunProStripRegistration,
      tenunProErrorBarRegistration,
      tenunProBarBackgroundRegistration,
      tenunProBarRaceRegistration,
      tenunProBarGradientRegistration,
      tenunProBarLabelRotationRegistration,
      tenunProBarRoundedRegistration,
      tenunProBarNormalizedRegistration,
      tenunProNegativeBarRegistration,
      tenunProBarBrushRegistration,
      tenunProRainfallRegistration,
      tenunProAreaPiecesRegistration,
      tenunProLineGradientRegistration,
      tenunProLineConfidenceBandRegistration,
      tenunProLineMarklineRegistration,
      tenunProLogAxisRegistration,
      tenunProFunctionPlotRegistration,
      tenunProDynamicTimeSeriesRegistration,
      tenunProIntradayLineRegistration,
      tenunProLineClickAddRegistration,
      tenunProMultiXAxesRegistration,
      tenunProLineStyleItemRegistration,
      tenunProLargeScaleAreaRegistration,
      tenunProAreaTimeAxisRegistration,
      tenunProSlopeRegistration,
      tenunProDumbbellRegistration,
      tenunProAreaBumpRegistration,
    ]);
