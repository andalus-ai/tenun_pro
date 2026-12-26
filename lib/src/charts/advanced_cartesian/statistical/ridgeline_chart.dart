import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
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

List<({double x, double d})> _kde1d(
  List<double> data,
  double xMin,
  double xMax,
  int steps,
) {
  if (data.isEmpty) return [];
  final n = data.length;
  final mean = data.fold(0.0, (a, b) => a + b) / n;
  final std = math
      .sqrt(data.fold(0.0, (a, b) => a + (b - mean) * (b - mean)) / n)
      .clamp(0.01, 1e9);
  final bw = std * math.pow(n, -0.2) * 1.06;
  return List.generate(steps + 1, (i) {
    final x = xMin + i / steps * (xMax - xMin);
    double d = 0;
    for (final v in data) {
      final z = (x - v) / bw;
      d += math.exp(-0.5 * z * z);
    }
    return (x: x, d: d / (n * bw * math.sqrt(2 * math.pi)));
  });
}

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

// ═══════════════════════════════════════════════════════════
// 1. RIDGELINE (JOY PLOT)
// ═══════════════════════════════════════════════════════════

/// Overlapping density curves, one per category, offset vertically.
/// JSON:
/// ```json
/// { "type": "ridgeline",
///   "categories": ["2021","2022","2023","2024"],
///   "series": [{
///     "data": [
///       [55,62,68,72,75,80,58,61],
///       [60,65,70,73,78,82,67,71],
///       [58,66,72,76,80,85,64,69],
///       [63,70,74,79,83,88,70,74]
///     ]
///   }]
/// }
class RidgelineChartConfig extends BaseChartConfig {
  final List<String> categories;
  final double overlap; // 0=no overlap, 1=full overlap
  final double fillOpacity;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  RidgelineChartConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.overlap = 0.5,
    this.fillOpacity = 0.7,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.ridgeline);

  @override
  Widget buildChart() => RidgelineChartWidget(config: this);

  factory RidgelineChartConfig.fromJson(Map<String, dynamic> json) {
    return RidgelineChartConfig(
      categories: _stringValues(json['categories']),
      series: _seriesValues(json['series']),
      overlap: JsonValue.doubleOrNull(json['overlap']) ?? 0.5,
      fillOpacity: JsonValue.doubleOrNull(json['fillOpacity']) ?? 0.7,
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
    'overlap': overlap,
    'fillOpacity': fillOpacity,
  };
}

class RidgelineChartWidget extends StatefulWidget {
  final RidgelineChartConfig config;
  const RidgelineChartWidget({super.key, required this.config});
  @override
  State<RidgelineChartWidget> createState() => _RidgeState();
}

class _RidgeState extends State<RidgelineChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  RidgelineChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _dataSignature = ChartDataSignature.fromConfig(widget.config).hash;
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(RidgelineChartWidget oldWidget) {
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
            painter: _RidgePainter(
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

class _RidgePainter extends ChartPainterBase {
  final RidgelineChartConfig config;
  final double progress;
  final String dataSignature;

  _RidgePainter({
    required this.config,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _RidgePainter old) =>
      old.progress != progress || old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = config.categories.length;
    if (n == 0 || config.series.isEmpty) return;
    final sp = theme.spacing;

    // collect all values for global X range
    final allVals = <double>[];
    for (final s in config.series) {
      for (final row in s.data ?? []) {
        allVals.addAll(_numericRowValues(row));
      }
    }
    if (allVals.isEmpty) return;
    var xMin = allVals.reduce(math.min);
    var xMax = allVals.reduce(math.max);
    if (xMin == xMax) {
      xMin -= 0.5;
      xMax += 0.5;
    }

    final plotL = sp.chartPaddingLeft + 60.0;
    final plotR = size.width - sp.chartPaddingRight;
    final plotT = sp.chartPaddingTop;
    final plotB = size.height - sp.chartPaddingBottom;
    final plotW = plotR - plotL;
    final rowH = (plotB - plotT) / (n - config.overlap * (n - 1));

    // Draw back-to-front (bottom cat first so upper ones paint over)
    final seriesData = config.series.first.data ?? [];
    for (int ci = n - 1; ci >= 0; ci--) {
      final color = theme.palette.colorObjectAt(ci);
      final baseY = plotT + ci * rowH * (1 - config.overlap);
      final vals = ci < seriesData.length
          ? _numericRowValues(seriesData[ci])
          : <double>[];

      if (vals.isEmpty) continue;
      final kdePts = _kde1d(vals, xMin, xMax, 80);
      final maxD = kdePts.map((p) => p.d).reduce(math.max).clamp(1e-9, 1e18);

      // Build path
      final path = Path()..moveTo(plotL, baseY + rowH);
      for (final p in kdePts) {
        final x = plotL + (p.x - xMin) / (xMax - xMin) * plotW;
        final h = (p.d / maxD) * rowH * progress;
        path.lineTo(x, baseY + rowH - h);
      }
      path.lineTo(plotR, baseY + rowH);
      path.close();

      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: config.fillOpacity)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawPath(path, paintCache.stroke(color, 1.5));

      // Category label
      final tp = textPainterCache.get(
        config.categories[ci],
        theme.typography.axisLabelStyle.copyWith(color: theme.axisLabelColor),
        maxWidth: 55,
        align: TextAlign.right,
      );
      tp.paint(
        canvas,
        Offset(plotL - tp.width - 6, baseY + rowH - tp.height - 4),
      );
    }

    // X axis tick labels
    const ticks = 5;
    for (int i = 0; i <= ticks; i++) {
      final x = plotL + i / ticks * plotW;
      final val = xMin + i / ticks * (xMax - xMin);
      final tp = textPainterCache.get(
        val.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, plotB + 2));
    }
    canvas.drawLine(Offset(plotL, plotB), Offset(plotR, plotB), axisPaint);
  }
}

// ═══════════════════════════════════════════════════════════
// 2. STRIP / DOT PLOT
// ═══════════════════════════════════════════════════════════

/// Every individual data point plotted as a dot on a strip per category.
/// Jitter added horizontally to avoid overplotting.
/// JSON:
/// ```json
/// { "type": "strip",
///   "categories": ["Group A","Group B","Group C"],
///   "series": [{
///     "data": [[55,60,58,72,45,68],[78,82,75,88,71,80],[40,52,48,61,44,56]]
///   }]}
/// ```
