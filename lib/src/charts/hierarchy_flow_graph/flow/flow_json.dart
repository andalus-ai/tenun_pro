import 'dart:ui';

import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/json_value.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

/// Shared defensive JSON reader for hierarchy and flow Pro charts.
///
/// Flow payloads often come from dashboards, BI exports, and generated JSON
/// where numbers and booleans are string encoded, and chart data may be placed
/// either at top level or inside the first series. This helper keeps each
/// config factory small while preserving a consistent parsing policy.
class FlowChartJson {
  const FlowChartJson._();

  static Map<String, dynamic> map(Object? raw) {
    return JsonValue.map(raw) ?? const <String, dynamic>{};
  }

  static List<Map<String, dynamic>> mapList(Object? raw) {
    return JsonValue.mapList(raw) ?? const <Map<String, dynamic>>[];
  }

  static Map<String, dynamic> firstSeries(Map<String, dynamic> json) {
    final series = mapList(json['series']);
    return series.isEmpty ? const <String, dynamic>{} : series.first;
  }

  static List<Map<String, dynamic>> seriesDataMaps(
    Map<String, dynamic> json, {
    List<String> topLevelKeys = const ['data'],
  }) {
    for (final key in topLevelKeys) {
      final rows = mapList(json[key]);
      if (rows.isNotEmpty) return rows;
    }

    final first = firstSeries(json);
    return mapList(first['data']);
  }

  static List<Map<String, dynamic>> seriesMapList(
    Map<String, dynamic> json,
    String key,
  ) {
    final rows = mapList(json[key]);
    if (rows.isNotEmpty) return rows;
    return mapList(firstSeries(json)[key]);
  }

  static String string(Object? raw, String fallback) {
    final value = JsonValue.string(raw)?.trim();
    return value == null || value.isEmpty ? fallback : value;
  }

  static String? stringOrNull(Object? raw) {
    final value = JsonValue.string(raw)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static List<String> stringList(Object? raw) {
    final values = JsonValue.stringList(raw);
    if (values != null) {
      return values
          .map((item) => item.trim())
          .where((item) {
            return item.isNotEmpty;
          })
          .toList(growable: false);
    }

    final text = stringOrNull(raw);
    if (text == null) return const <String>[];
    return text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  static bool boolOr(Object? raw, bool fallback) {
    return JsonValue.boolOrNull(raw) ?? fallback;
  }

  static int intOr(Object? raw, int fallback) {
    return JsonValue.intOrNull(raw) ?? fallback;
  }

  static int nonNegativeInt(Object? raw, int fallback) {
    final value = intOr(raw, fallback);
    return value < 0 ? fallback : value;
  }

  static double? doubleOrNull(Object? raw) {
    return JsonValue.doubleOrNull(raw);
  }

  static double doubleOr(Object? raw, double fallback) {
    return doubleOrNull(raw) ?? fallback;
  }

  static double nonNegativeDouble(Object? raw, double fallback) {
    final value = doubleOr(raw, fallback);
    return value < 0 ? fallback : value;
  }

  static double positiveDouble(Object? raw, double fallback) {
    final value = doubleOr(raw, fallback);
    return value <= 0 ? fallback : value;
  }

  static double fraction(
    Object? raw,
    double fallback, {
    double min = 0,
    double max = 1,
  }) {
    final value = doubleOr(raw, fallback);
    return value.clamp(min, max).toDouble();
  }

  static Color color(Object? raw, Color fallback) {
    if (raw is Color) return raw;
    final text = stringOrNull(raw);
    if (text == null) return fallback;
    try {
      return colorCache.resolve(text);
    } catch (_) {
      final normalized = _normalizeColorText(text);
      final parsed = int.tryParse(normalized, radix: 16);
      if (parsed == null) return fallback;
      return Color(normalized.length <= 6 ? 0xFF000000 | parsed : parsed);
    }
  }

  static DateTime date(Object? raw, DateTime fallback) {
    if (raw is DateTime) return raw;
    final text = stringOrNull(raw);
    if (text == null) return fallback;
    try {
      if (_compactDatePattern.hasMatch(text)) {
        return DateTime(
          int.parse(text.substring(0, 4)),
          int.parse(text.substring(4, 6)),
          int.parse(text.substring(6, 8)),
        );
      }
      return DateTime.parse(text);
    } catch (_) {
      return fallback;
    }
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

  static final RegExp _compactDatePattern = RegExp(r'^\d{8}$');
}
