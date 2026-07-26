import 'dart:math' as math;
import 'dart:ui';

import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/json_value.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

/// Shared defensive JSON reader for financial Pro charts.
///
/// Market-data APIs often serialize prices, volume, and flags as strings.
/// This helper keeps financial chart configs tolerant of those payloads while
/// preserving a single parsing policy for OHLC maps, tuples, colors, and
/// display options.
class FinancialJson {
  const FinancialJson._();

  static List<dynamic> list(Object? raw) {
    return JsonValue.list(raw) ?? const <dynamic>[];
  }

  static Map<String, dynamic> map(Object? raw) {
    return JsonValue.map(raw) ?? const <String, dynamic>{};
  }

  static bool boolOr(Object? raw, bool fallback) {
    return JsonValue.boolOrNull(raw) ?? fallback;
  }

  static int positiveInt(Object? raw, int fallback) {
    final value = JsonValue.intOrNull(raw) ?? fallback;
    return value < 1 ? fallback : value;
  }

  static double? doubleOrNull(Object? raw) {
    return JsonValue.doubleOrNull(raw);
  }

  static double ratio(Object? raw, double fallback) {
    return (JsonValue.doubleOrNull(raw) ?? fallback).clamp(0.0, 1.0).toDouble();
  }

  static Color color(Object? raw, Color fallback) {
    if (raw is Color) return raw;
    final text = JsonValue.string(raw);
    if (text == null || text.isEmpty) return fallback;
    try {
      return colorCache.resolve(text);
    } catch (_) {
      final normalized = _normalizeColorText(text);
      final parsed = int.tryParse(normalized, radix: 16);
      if (parsed == null) return fallback;
      return Color(normalized.length <= 6 ? 0xFF000000 | parsed : parsed);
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

  static List<dynamic> seriesData(Object? rawSeries, Object? rawData) {
    final data = list(rawData);
    if (data.isNotEmpty) return data;

    final series = list(rawSeries);
    if (series.isEmpty) return const <dynamic>[];
    final firstSeries = map(series.first);
    return list(firstSeries['data']);
  }

  static List<String>? xAxisLabels(Map<String, dynamic> json) {
    final xAxis = map(json['xAxis']);
    final labels = JsonValue.stringList(xAxis['data']);
    if (labels != null && labels.isNotEmpty) return labels;
    final categories = JsonValue.stringList(
      json['categories'] ?? json['labels'] ?? json['xLabels'],
    );
    return categories == null || categories.isEmpty ? null : categories;
  }

  static String resolveDate(
    Object? item,
    int index,
    List<String>? xAxisLabels,
  ) {
    final mapItem = JsonValue.map(item);
    if (mapItem != null) {
      return JsonValue.string(mapItem['date'] ?? mapItem['time']) ??
          _fallbackDate(index, xAxisLabels);
    }

    final row = JsonValue.list(item);
    if (row != null &&
        row.isNotEmpty &&
        JsonValue.doubleOrNull(row.first) == null) {
      return row.first.toString();
    }

    return _fallbackDate(index, xAxisLabels);
  }

  static FinancialOhlcValues? barFromMap(Map item, String date) {
    final open = doubleOrNull(item['open']);
    final high = doubleOrNull(item['high']);
    final low = doubleOrNull(item['low']);
    final close = doubleOrNull(item['close']);
    if (open == null || high == null || low == null || close == null) {
      return null;
    }
    return _barFromValues(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: doubleOrNull(item['volume']),
    );
  }

  static FinancialOhlcValues? barFromTuple(List item, String date) {
    final direct = _tupleValues(item, base: 0);
    if (direct != null) return direct(date);
    if (item.length < 5) return null;
    final withLabel = _tupleValues(item, base: 1);
    return withLabel == null ? null : withLabel(item.first.toString());
  }

  static FinancialOhlcValues normalizedBarFromJson(Map<String, dynamic> json) {
    final open = doubleOrNull(json['open']);
    final high = doubleOrNull(json['high']);
    final low = doubleOrNull(json['low']);
    final close = doubleOrNull(json['close']);
    final fallback = close ?? open ?? high ?? low ?? 0;
    return _normalizedBar(
      date: JsonValue.string(json['date'] ?? json['time']) ?? '',
      open: open ?? fallback,
      high: high ?? math.max(open ?? fallback, close ?? fallback),
      low: low ?? math.min(open ?? fallback, close ?? fallback),
      close: close ?? fallback,
      volume: doubleOrNull(json['volume']),
    );
  }

  static FinancialOhlcValues? _barFromValues({
    required String date,
    required double open,
    required double high,
    required double low,
    required double close,
    required double? volume,
  }) {
    if (!_hasValidRange(open: open, high: high, low: low, close: close)) {
      return null;
    }
    return FinancialOhlcValues(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    );
  }

  static FinancialOhlcValues _normalizedBar({
    required String date,
    required double open,
    required double high,
    required double low,
    required double close,
    required double? volume,
  }) {
    final normalizedHigh = math.max(math.max(high, open), close);
    final normalizedLow = math.min(math.min(low, open), close);
    return FinancialOhlcValues(
      date: date,
      open: open,
      high: normalizedHigh,
      low: normalizedLow,
      close: close,
      volume: volume,
    );
  }

  static FinancialOhlcValues? Function(String date)? _tupleValues(
    List item, {
    required int base,
  }) {
    if (item.length < base + 4) return null;
    final open = doubleOrNull(item[base]);
    final high = doubleOrNull(item[base + 1]);
    final low = doubleOrNull(item[base + 2]);
    final close = doubleOrNull(item[base + 3]);
    if (open == null || high == null || low == null || close == null) {
      return null;
    }
    return (date) => _barFromValues(
      date: date,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: doubleOrNull(item.length > base + 4 ? item[base + 4] : null),
    );
  }

  static bool _hasValidRange({
    required double open,
    required double high,
    required double low,
    required double close,
  }) {
    if (high < low) return false;
    if (high < open || high < close) return false;
    if (low > open || low > close) return false;
    return true;
  }

  static String _fallbackDate(int index, List<String>? xAxisLabels) {
    if (xAxisLabels != null && index < xAxisLabels.length) {
      return xAxisLabels[index];
    }
    return 'T${index + 1}';
  }

  static String _normalizeColorText(String text) {
    var normalized = text.trim().toLowerCase();
    if (normalized.startsWith('#')) normalized = normalized.substring(1);
    if (normalized.startsWith('0x')) normalized = normalized.substring(2);
    if (normalized.length == 3) {
      normalized = normalized.split('').map((char) => '$char$char').join();
    }
    return normalized.length == 6 || normalized.length == 8 ? normalized : '';
  }
}

/// Parsed OHLC row read from flexible JSON before chart model construction.
class FinancialOhlcValues {
  final String date;
  final double open;
  final double high;
  final double low;
  final double close;
  final double? volume;

  const FinancialOhlcValues({
    required this.date,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume,
  });
}
