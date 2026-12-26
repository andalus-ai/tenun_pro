import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_controller.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/xyaxis.dart';
import 'package:tenun_core/core/base_config.dart';
import '../business_ai_ml_json.dart';
import 'pareto_chart.dart';

/// Configuration for Pareto charts, which combine bars and a line to show
/// individual values and the cumulative total (80/20 rule).
class ParetoChartConfig extends BaseChartConfig {
  final XYAxis? xAxis;
  final XYAxis? yAxis;

  /// Color for the cumulative percentage line.
  final Color lineIndicatorColor;

  /// Whether to automatically sort data descending by value.
  final bool autoSort;

  ParetoChartConfig({
    required super.series,
    this.xAxis,
    this.yAxis,
    this.lineIndicatorColor = Colors.orange,
    this.autoSort = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
    super.theme,
    super.controller,
    super.xAxisConfig,
    super.yAxisConfig,
  }) : super(type: ChartType.pareto);

  factory ParetoChartConfig.fromJson(Map<String, dynamic> json) {
    return ParetoChartConfig(
      series: BusinessAiMlJson.series(json['series']),
      xAxis: BusinessAiMlJson.axis(json['xAxis']),
      yAxis: BusinessAiMlJson.axis(json['yAxis']),
      lineIndicatorColor: BusinessAiMlJson.color(
        json['lineIndicatorColor'],
        Colors.orange,
      ),
      autoSort: BusinessAiMlJson.boolOr(json['autoSort'], true),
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
  Widget buildChart() => ParetoChartWidget(config: this);

  @override
  BaseChartConfig withTheme(ChartTheme theme) {
    return ParetoChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      lineIndicatorColor: lineIndicatorColor,
      autoSort: autoSort,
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
    return ParetoChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      lineIndicatorColor: lineIndicatorColor,
      autoSort: autoSort,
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
