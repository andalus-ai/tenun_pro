import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_controller.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/xyaxis.dart';
import 'package:tenun_core/core/base_config.dart';
import '../business_ai_ml_json.dart';
import 's_curve_chart.dart';

/// Configuration for S-Curve charts, used extensively in project management
/// to track cumulative progress or cost over time.
class SCurveChartConfig extends BaseChartConfig {
  final XYAxis? xAxis;
  final XYAxis? yAxis;

  /// Whether to automatically calculate the cumulative sum of the data.
  /// If true, the chart will transform raw periodic data into cumulative data.
  final bool autoCumulative;

  /// The target value (e.g., 100% or total budget).
  final double? targetValue;

  SCurveChartConfig({
    required super.series,
    this.xAxis,
    this.yAxis,
    this.autoCumulative = true,
    this.targetValue,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
    super.theme,
    super.controller,
    super.xAxisConfig,
    super.yAxisConfig,
  }) : super(type: ChartType.sCurve);

  factory SCurveChartConfig.fromJson(Map<String, dynamic> json) {
    return SCurveChartConfig(
      series: BusinessAiMlJson.series(json['series']),
      xAxis: BusinessAiMlJson.axis(json['xAxis']),
      yAxis: BusinessAiMlJson.axis(json['yAxis']),
      autoCumulative: BusinessAiMlJson.boolOr(json['autoCumulative'], true),
      targetValue: BusinessAiMlJson.doubleOrNull(json['targetValue']),
      title: BusinessAiMlJson.title(json['title']),
      tooltip: BusinessAiMlJson.tooltip(json['tooltip']),
      legend: BusinessAiMlJson.legend(json['legend']),
      toolbox: BusinessAiMlJson.toolbox(json['toolbox']),
      grid: BusinessAiMlJson.grid(json['grid']),
      theme: BusinessAiMlJson.theme(json['theme']),
      xAxisConfig: BusinessAiMlJson.axisConfig(json['xAxisConfig']),
      yAxisConfig: BusinessAiMlJson.axisConfig(json['yAxisConfig']),
      controller: json['controller'],
    );
  }

  @override
  Widget buildChart() => SCurveChartWidget(config: this);

  @override
  Map<String, dynamic> toJson() {
    final base = super.toJson();
    return {
      ...base,
      if (xAxis != null) 'xAxis': xAxis!.toJson(),
      if (yAxis != null) 'yAxis': yAxis!.toJson(),
      'autoCumulative': autoCumulative,
      if (targetValue != null) 'targetValue': targetValue,
    };
  }

  @override
  BaseChartConfig withTheme(ChartTheme theme) {
    return SCurveChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      autoCumulative: autoCumulative,
      targetValue: targetValue,
      title: title,
      tooltip: tooltip,
      legend: legend,
      toolbox: toolbox,
      grid: grid,
      theme: theme,
      controller: controller,
      xAxisConfig: xAxisConfig,
      yAxisConfig: yAxisConfig,
    );
  }

  @override
  BaseChartConfig withController(ChartController controller) {
    return SCurveChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      autoCumulative: autoCumulative,
      targetValue: targetValue,
      title: title,
      tooltip: tooltip,
      legend: legend,
      toolbox: toolbox,
      grid: grid,
      theme: theme,
      controller: controller,
      xAxisConfig: xAxisConfig,
      yAxisConfig: yAxisConfig,
    );
  }
}
