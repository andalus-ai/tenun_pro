import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_controller.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/xyaxis.dart';
import 'package:tenun_core/core/base_config.dart';
import '../business_ai_ml_json.dart';
import 'roc_curve_chart.dart';

/// Configuration for ROC (Receiver Operating Characteristic) curves.
class ROCCurveChartConfig extends BaseChartConfig {
  final XYAxis? xAxis;
  final XYAxis? yAxis;

  /// Whether to show the diagonal chance line (y = x)
  final bool showChanceLine;

  /// Color for the chance line
  final Color chanceLineColor;

  ROCCurveChartConfig({
    required super.series,
    this.xAxis,
    this.yAxis,
    this.showChanceLine = true,
    this.chanceLineColor = Colors.grey,
    super.title,
    super.theme = ChartTheme.light,
    super.controller,
  }) : super(type: ChartType.rocCurve);

  factory ROCCurveChartConfig.fromJson(Map<String, dynamic> json) {
    return ROCCurveChartConfig(
      series: BusinessAiMlJson.series(json['series']),
      xAxis: BusinessAiMlJson.axis(json['xAxis']),
      yAxis: BusinessAiMlJson.axis(json['yAxis']),
      showChanceLine: BusinessAiMlJson.boolOr(json['showChanceLine'], true),
      chanceLineColor: BusinessAiMlJson.color(
        json['chanceLineColor'],
        Colors.grey,
      ),
      title: BusinessAiMlJson.title(json['title']),
      theme: BusinessAiMlJson.theme(json['theme']),
      controller: json['controller'],
    );
  }

  @override
  Widget buildChart() => ROCCurveChartWidget(config: this);

  @override
  BaseChartConfig withTheme(ChartTheme theme) {
    return ROCCurveChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      showChanceLine: showChanceLine,
      chanceLineColor: chanceLineColor,
      title: title,
      theme: theme,
      controller: controller,
    );
  }

  @override
  BaseChartConfig withController(ChartController controller) {
    return ROCCurveChartConfig(
      series: series,
      xAxis: xAxis,
      yAxis: yAxis,
      showChanceLine: showChanceLine,
      chanceLineColor: chanceLineColor,
      title: title,
      theme: theme,
      controller: controller,
    );
  }
}
