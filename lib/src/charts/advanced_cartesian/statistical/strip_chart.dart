import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_processor.dart';
import 'package:tenun_core/core/chart_data_signature.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/json_value.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/series.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

List<String> _stringValues(Object? raw) =>
    JsonValue.stringList(raw) ?? const <String>[];

List<Series> _seriesValues(Object? raw) {
  final rawSeries = JsonValue.list(raw) ?? const <dynamic>[];
  return rawSeries
      .map(JsonValue.map)
      .whereType<Map<String, dynamic>>()
      .map(Series.fromJson)
      .toList(growable: false);
}

List<double> _numericRowValues(Object? row) {
  final rawList = JsonValue.list(row);
  if (rawList != null) {
    final values = <double>[];
    for (final item in rawList) {
      final parsed = JsonValue.doubleOrNull(item);
      if (parsed != null) values.add(parsed);
    }
    return values;
  }

  final scalar = JsonValue.doubleOrNull(row);
  return scalar == null ? const <double>[] : <double>[scalar];
}

class StripChartConfig extends BaseChartConfig {
  final List<String> categories;
  final double dotRadius;
  final double dotOpacity;
  final bool showMean;
  final bool showMedian;
  final int jitterSeed;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  StripChartConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.dotRadius = 4.0,
    this.dotOpacity = 0.65,
    this.showMean = true,
    this.showMedian = false,
    this.jitterSeed = 42,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.strip);

  @override
  Widget buildChart() => StripChartWidget(config: this);

  factory StripChartConfig.fromJson(Map<String, dynamic> json) {
    return StripChartConfig(
      categories: _stringValues(json['categories']),
      series: _seriesValues(json['series']),
      dotRadius: JsonValue.doubleOrNull(json['dotRadius']) ?? 4.0,
      dotOpacity: JsonValue.doubleOrNull(json['dotOpacity']) ?? 0.65,
      showMean: JsonValue.boolOrNull(json['showMean']) ?? true,
      showMedian: JsonValue.boolOrNull(json['showMedian']) ?? false,
      title: json['title'] != null ? TitlesData.fromJson(json['title']) : null,
      tooltip: json['tooltip'] != null
          ? ChartTooltip.fromJson(json['tooltip'])
          : null,
      legend: json['legend'] != null
          ? ChartLegend.fromJson(json['legend'])
          : null,
      toolbox: json['toolbox'] != null
          ? ChartToolbox.fromJson(json['toolbox'])
          : null,
      grid: json['grid'] != null ? GridData.fromJson(json['grid']) : null,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    'categories': categories,
    'dotRadius': dotRadius,
    'dotOpacity': dotOpacity,
    'showMean': showMean,
    'showMedian': showMedian,
    'jitterSeed': jitterSeed,
  };
}

class StripChartWidget extends StatefulWidget {
  final StripChartConfig config;
  const StripChartWidget({super.key, required this.config});
  @override
  State<StripChartWidget> createState() => _StripState();
}

class _StripState extends State<StripChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  StripChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _dataSignature = ChartDataSignature.fromConfig(widget.config).hash;
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(StripChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(widget.config).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (cfg.title?.text != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Text(
            cfg.title!.text!,
            style: cfg.theme.typography.titleStyle.copyWith(
              color: cfg.theme.titleColor,
            ),
          ),
        ),
      Expanded(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _StripPainter(
              config: cfg,
              progress: _anim.value,
              dataSignature: _dataSignature,
            ),
          ),
        ),
      ),
    ],
  );
}

class _StripPainter extends ChartPainterBase {
  final StripChartConfig config;
  final double progress;
  final String dataSignature;

  _StripPainter({
    required this.config,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _StripPainter old) =>
      old.progress != progress || old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = config.categories.length;
    if (n == 0 || config.series.isEmpty) return;
    final sp = theme.spacing;

    final seriesData = config.series.first.data ?? [];
    final allVals = <double>[];
    for (final row in seriesData) {
      allVals.addAll(_numericRowValues(row));
    }
    if (allVals.isEmpty) return;

    final yMin = allVals.reduce(math.min);
    final yMax = allVals.reduce(math.max);
    final ySpan = (yMax - yMin).abs();
    final pad = ySpan == 0 ? 1.0 : ySpan * 0.1;
    final vp = ChartViewport(
      left: sp.chartPaddingLeft,
      top: sp.chartPaddingTop,
      right: size.width - sp.chartPaddingRight,
      bottom: size.height - sp.chartPaddingBottom,
      dataMinX: 0,
      dataMaxX: n.toDouble(),
      dataMinY: yMin - pad,
      dataMaxY: yMax + pad,
    );

    final yTicks = ChartDataProcessor.niceYTicks(vp.dataMinY, vp.dataMaxY);
    drawHorizontalGrid(canvas, vp, yTicks);
    drawYAxisLabels(canvas, vp, yTicks, (v) => v.toStringAsFixed(1));

    final slotW = vp.width / n;
    final jitterW = slotW * 0.35;
    final rng = math.Random(config.jitterSeed);

    for (int ci = 0; ci < n; ci++) {
      final row = ci < seriesData.length ? seriesData[ci] : null;
      if (row == null) continue;
      final vals = _numericRowValues(row);
      if (vals.isEmpty) continue;

      final cx = vp.left + (ci + 0.5) * slotW;
      final color = theme.palette.colorObjectAt(ci);

      for (final v in vals) {
        final cy = vp.toCanvasY(vp.dataMinY + (v - vp.dataMinY) * progress);
        final jx = cx + (rng.nextDouble() - 0.5) * jitterW;
        canvas.drawCircle(
          Offset(jx, cy),
          config.dotRadius,
          Paint()
            ..color = color.withValues(alpha: config.dotOpacity)
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }

      // Mean line
      if (config.showMean) {
        final mean = vals.fold(0.0, (a, b) => a + b) / vals.length;
        final my = vp.toCanvasY(mean);
        canvas.drawLine(
          Offset(cx - slotW * 0.3, my),
          Offset(cx + slotW * 0.3, my),
          paintCache.stroke(color, 2.5),
        );
      }

      // Median line
      if (config.showMedian) {
        final sorted = [...vals]..sort();
        final nm = sorted.length;
        final med = nm % 2 == 0
            ? (sorted[nm ~/ 2 - 1] + sorted[nm ~/ 2]) / 2
            : sorted[nm ~/ 2].toDouble();
        final medy = vp.toCanvasY(med);
        canvas.drawLine(
          Offset(cx - slotW * 0.25, medy),
          Offset(cx + slotW * 0.25, medy),
          paintCache.stroke(Colors.black54, 1.5),
        );
      }
    }

    drawXAxisLabels(
      canvas,
      vp,
      config.categories,
      List.generate(n, (i) => vp.left + (i + 0.5) * slotW),
    );
    canvas.drawLine(
      Offset(vp.left, vp.bottom),
      Offset(vp.right, vp.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(vp.left, vp.top),
      Offset(vp.left, vp.bottom),
      axisPaint,
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 3. ERROR BAR CHART
// ═══════════════════════════════════════════════════════════

/// Mean value bars/lines with ± error whiskers.
/// Supports asymmetric errors, CI ranges, and multiple series.
/// JSON:
/// ```json
/// { "type": "errorBar",
///   "categories": ["Method A","Method B","Method C"],
///   "series": [{
///     "name": "Accuracy",
///     "data": [
///       { "mean": 0.82, "lower": 0.76, "upper": 0.88 },
///       { "mean": 0.79, "lower": 0.74, "upper": 0.84 },
///       { "mean": 0.91, "lower": 0.87, "upper": 0.95 }
///     ]
///   }]}
/// ```
