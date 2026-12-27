import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_axis_config.dart';
import 'package:tenun_core/core/chart_data_value_reader.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_series_json.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/json_value.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/series.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';
import 'package:tenun_core/core/xyaxis.dart';

/// Shared defensive JSON reader for Business and AI/ML Pro charts.
///
/// These charts commonly receive model metrics from dashboards, notebooks, and
/// API responses where numeric and boolean values may be string encoded. This
/// helper keeps each config factory small while preserving a consistent parsing
/// policy across ROC, confusion matrix, S-curve, Pareto, and indicator charts.
class BusinessAiMlJson {
  const BusinessAiMlJson._();

  static List<Series> series(Object? raw) {
    return ChartSeriesJson.mapList(
      raw,
    ).map(Series.fromJson).toList(growable: false);
  }

  static XYAxis? axis(Object? raw) {
    if (raw == null) return null;
    return XYAxis.fromJson(raw);
  }

  static ChartAxisConfig? axisConfig(Object? raw) {
    if (raw == null) return null;
    return ChartAxisConfig.fromJson(raw);
  }

  static TitlesData? title(Object? raw) {
    if (raw == null) return null;
    final json = JsonValue.map(raw);
    return json == null
        ? TitlesData(text: JsonValue.string(raw))
        : TitlesData.fromJson(json);
  }

  static ChartTooltip? tooltip(Object? raw) {
    return raw == null ? null : ChartTooltip.fromJson(raw);
  }

  static ChartLegend? legend(Object? raw) {
    return raw == null ? null : ChartLegend.fromJson(raw);
  }

  static ChartToolbox? toolbox(Object? raw) {
    return raw == null ? null : ChartToolbox.fromJson(raw);
  }

  static GridData? grid(Object? raw) {
    return raw == null ? null : GridData.fromJson(raw);
  }

  static ChartTheme? theme(Object? raw) {
    return raw == null ? null : ChartTheme.fromJson(raw);
  }

  static String string(Object? raw, String fallback) {
    final value = JsonValue.string(raw);
    return value == null || value.isEmpty ? fallback : value;
  }

  static String? stringOrNull(Object? raw) {
    final value = JsonValue.string(raw);
    return value == null || value.isEmpty ? null : value;
  }

  static List<String> stringList(Object? raw) {
    return JsonValue.stringList(raw) ?? const <String>[];
  }

  static double? doubleOrNull(Object? raw) {
    return ChartDataValueReader.yValueOrNull(raw);
  }

  static double doubleOr(Object? raw, double fallback) {
    return doubleOrNull(raw) ?? fallback;
  }

  static int intOr(Object? raw, int fallback) {
    return JsonValue.intOrNull(raw) ?? fallback;
  }

  static bool boolOr(Object? raw, bool fallback) {
    return JsonValue.boolOrNull(raw) ?? fallback;
  }

  static Color color(Object? raw, Color fallback) {
    if (raw is Color) return raw;
    final parsedNumber = JsonValue.intOrNull(raw);
    if (parsedNumber != null) return Color(parsedNumber);

    final text = JsonValue.string(raw)?.trim();
    if (text == null || text.isEmpty) return fallback;

    final normalized = _normalizeColorText(text);
    final parsed = int.tryParse(normalized, radix: 16);
    if (parsed == null) return fallback;
    return Color(normalized.length <= 6 ? 0xFF000000 | parsed : parsed);
  }

  static String indicatorLabel(Map<String, dynamic> json) {
    final label = JsonValue.string(json['label']);
    if (label != null && label.isNotEmpty) return label;

    final titleJson = JsonValue.map(json['title']);
    final titleText =
        JsonValue.string(titleJson?['text']) ??
        (titleJson == null ? JsonValue.string(json['title']) : null);
    return titleText == null || titleText.isEmpty ? 'KPI' : titleText;
  }

  static List<List<int>> confusionMatrix(
    Map<String, dynamic> json, {
    required int labelCount,
  }) {
    final raw =
        json['data'] ?? ChartSeriesJson.firstSeries(json['series'])['data'];
    final parsed = _parseIntMatrix(raw);
    final inferredSize = parsed.fold<int>(
      parsed.length,
      (max, row) => row.length > max ? row.length : max,
    );
    final size = labelCount > 0 ? labelCount : inferredSize;
    if (size <= 0) return const <List<int>>[];

    return List<List<int>>.generate(size, (rowIndex) {
      final row = rowIndex < parsed.length ? parsed[rowIndex] : const <int>[];
      return List<int>.generate(
        size,
        (columnIndex) => columnIndex < row.length ? row[columnIndex] : 0,
        growable: false,
      );
    }, growable: false);
  }

  static List<String> labelsForMatrix(Object? rawLabels, List<List<int>> data) {
    final labels = stringList(rawLabels);
    if (labels.isNotEmpty) return labels;
    return List<String>.generate(
      data.length,
      (index) => 'Class ${index + 1}',
      growable: false,
    );
  }

  static ({double x, double y})? rocPoint(
    Object? raw,
    int index,
    int totalPoints,
  ) {
    final scalar = JsonValue.doubleOrNull(raw);
    if (scalar != null) {
      final denominator = totalPoints <= 1 ? 1 : totalPoints - 1;
      return (x: index / denominator, y: scalar.clamp(0.0, 1.0).toDouble());
    }

    final point = ChartDataValueReader.cartesian(raw, index);
    if (point == null) return null;
    return (
      x: point.x.clamp(0.0, 1.0).toDouble(),
      y: point.y.clamp(0.0, 1.0).toDouble(),
    );
  }

  static List<List<int>> _parseIntMatrix(Object? raw) {
    final rows = JsonValue.list(raw) ?? const <dynamic>[];
    return [
      for (final row in rows)
        if (JsonValue.intList(row) case final parsed? when parsed.isNotEmpty)
          parsed,
    ];
  }

  static String _normalizeColorText(String text) {
    var normalized = text.toLowerCase();
    if (normalized.startsWith('#')) normalized = normalized.substring(1);
    if (normalized.startsWith('0x')) normalized = normalized.substring(2);
    if (normalized.length == 3) {
      normalized = normalized.split('').map((char) => '$char$char').join();
    }
    if (normalized.length == 6) return normalized;
    if (normalized.length == 8) return normalized;
    return '';
  }
}
