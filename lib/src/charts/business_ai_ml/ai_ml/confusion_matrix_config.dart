import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_controller.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/base_config.dart';
import '../business_ai_ml_json.dart';
import 'confusion_matrix_chart.dart';

/// Configuration for Confusion Matrix charts, used for classification model evaluation.
class ConfusionMatrixChartConfig extends BaseChartConfig {
  /// Labels for the classes (e.g., ['Cat', 'Dog', 'Bird'])
  final List<String> labels;

  /// Matrix data (rows = Actual, columns = Predicted)
  final List<List<int>> data;

  /// Color used for correctly predicted cells (the diagonal)
  final Color baseColor;

  /// Whether to show percentages in each cell
  final bool showPercentages;

  ConfusionMatrixChartConfig({
    required this.labels,
    required this.data,
    this.baseColor = Colors.blue,
    this.showPercentages = true,
    super.title,
    super.theme = ChartTheme.light,
    super.controller,
  }) : super(type: ChartType.confusionMatrix, series: []);

  factory ConfusionMatrixChartConfig.fromJson(Map<String, dynamic> json) {
    final rawLabels = json['labels'] ?? json['classes'] ?? json['categories'];
    final initialLabels = BusinessAiMlJson.stringList(rawLabels);
    final data = BusinessAiMlJson.confusionMatrix(
      json,
      labelCount: initialLabels.length,
    );
    final labels = initialLabels.isEmpty
        ? BusinessAiMlJson.labelsForMatrix(rawLabels, data)
        : initialLabels;

    return ConfusionMatrixChartConfig(
      labels: labels,
      data: data,
      baseColor: BusinessAiMlJson.color(json['baseColor'], Colors.blue),
      showPercentages: BusinessAiMlJson.boolOr(json['showPercentages'], true),
      title: BusinessAiMlJson.title(json['title']),
      theme: BusinessAiMlJson.theme(json['theme']),
    );
  }

  @override
  Widget buildChart() => ConfusionMatrixChartWidget(config: this);

  @override
  BaseChartConfig withTheme(ChartTheme theme) {
    return ConfusionMatrixChartConfig(
      labels: labels,
      data: data,
      baseColor: baseColor,
      showPercentages: showPercentages,
      title: title,
      theme: theme,
      controller: controller,
    );
  }

  @override
  BaseChartConfig withController(ChartController controller) {
    return ConfusionMatrixChartConfig(
      labels: labels,
      data: data,
      baseColor: baseColor,
      showPercentages: showPercentages,
      title: title,
      theme: theme,
      controller: controller,
    );
  }
}
