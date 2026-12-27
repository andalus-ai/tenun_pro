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
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/series.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

// 1. SLOPE CHART
// ═══════════════════════════════════════════════════════════
///
/// Shows change between exactly two time-points / conditions as
/// sloped lines.  Each series produces one line from column-A to
/// column-B, labelled on both ends.
///
/// JSON:
/// ```json
/// { "type":"slope",
///   "columnLabels":["2020","2024"],
///   "series":[
///     {"name":"Revenue",  "data":[42, 78]},
///     {"name":"Costs",    "data":[55, 61]},
///     {"name":"Headcount","data":[120,95]}
///   ]}
/// ```
class SlopeChartConfig extends BaseChartConfig {
  final List<String> columnLabels;
  final bool showDelta; // show % change label on the line
  final bool showEndLabels;
  final double lineWidth;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  SlopeChartConfig({
    required this.columnLabels,
    required super.series,
    this.theme = ChartTheme.light,
    this.showDelta = true,
    this.showEndLabels = true,
    this.lineWidth = 2.0,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.slope);

  @override
  Widget buildChart() => SlopeChartWidget(config: this);

  factory SlopeChartConfig.fromJson(Map<String, dynamic> json) {
    final cols = (json['columnLabels'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (json['series'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Series.fromJson)
        .toList();
    return SlopeChartConfig(
      columnLabels: cols,
      series: s,
      showDelta: json['showDelta'] as bool? ?? true,
      showEndLabels: json['showEndLabels'] as bool? ?? true,
      lineWidth: (json['lineWidth'] as num?)?.toDouble() ?? 2.0,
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
    'columnLabels': columnLabels,
    'showDelta': showDelta,
    'showEndLabels': showEndLabels,
    'lineWidth': lineWidth,
  };
}

class SlopeChartWidget extends StatefulWidget {
  final SlopeChartConfig config;
  const SlopeChartWidget({super.key, required this.config});
  @override
  State<SlopeChartWidget> createState() => _SlopeState();
}

class _SlopeState extends State<SlopeChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  SlopeChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _dataSignature = ChartDataSignature.fromConfig(widget.config).hash;
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(SlopeChartWidget oldWidget) {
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
            painter: _SlopePainter(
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

class _SlopePainter extends ChartPainterBase {
  final SlopeChartConfig config;
  final double progress;
  final String dataSignature;

  _SlopePainter({
    required this.config,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _SlopePainter old) =>
      old.progress != progress || old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    if (config.series.isEmpty) return;
    const labelW = 72.0, dotR = 5.0, padV = 32.0;
    final plotL = labelW, plotR = size.width - labelW;
    final plotT = padV + 20, plotB = size.height - padV;

    // Collect all values to determine Y range
    final allVals = <double>[];
    for (final s in config.series) {
      final d = s.data;
      if (d != null && d.length >= 2) {
        allVals.add((d[0] as num).toDouble());
        allVals.add((d[1] as num).toDouble());
      }
    }
    if (allVals.isEmpty) return;
    final yMin = allVals.reduce(math.min);
    final yMax = allVals.reduce(math.max);
    final yPad = (yMax - yMin) * 0.1 + 0.001;
    final yRange = (yMax - yMin + yPad * 2);

    double toY(double v) =>
        plotB - ((v - yMin + yPad) / yRange) * (plotB - plotT);

    // Column header labels
    final cols = config.columnLabels.length >= 2
        ? config.columnLabels
        : ['Before', 'After'];
    for (int ci = 0; ci < 2; ci++) {
      final x = ci == 0 ? plotL : plotR;
      final tp = textPainterCache.get(
        cols[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.titleColor,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, padV - tp.height - 4));
    }

    // Grid lines for Y ticks
    final yTicks = ChartDataProcessor.niceYTicks(yMin, yMax);
    final vp = ChartViewport(
      left: plotL,
      top: plotT,
      right: plotR,
      bottom: plotB,
      dataMinX: 0,
      dataMaxX: 1,
      dataMinY: yMin - yPad,
      dataMaxY: yMax + yPad,
    );
    drawHorizontalGrid(canvas, vp, yTicks);
    drawYAxisLabels(canvas, vp, yTicks, (v) => v.toStringAsFixed(0));

    // Lines
    for (int si = 0; si < config.series.length; si++) {
      final s = config.series[si];
      final d = s.data;
      if (d == null || d.length < 2) continue;
      final v0 = (d[0] as num).toDouble();
      final v1 = (d[1] as num).toDouble();
      final color = theme.seriesColor(si, explicitColor: s.color);

      final y0 = toY(v0);
      final y1raw = toY(v1);
      // Animate y1 toward its final position from y0
      final y1 = y0 + (y1raw - y0) * progress;

      // Line
      canvas.drawLine(
        Offset(plotL, y0),
        Offset(plotR, y1),
        paintCache.stroke(color, config.lineWidth),
      );

      // Dots
      canvas.drawCircle(
        Offset(plotL, y0),
        dotR,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawCircle(
        Offset(plotR, y1),
        dotR,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      if (config.showEndLabels) {
        // Left label: "Name: value"
        final lbl0 = '${s.name ?? ''}: ${v0.toStringAsFixed(1)}';
        final tp0 = textPainterCache.get(
          lbl0,
          theme.typography.axisLabelStyle.copyWith(color: color, fontSize: 9.5),
          maxWidth: labelW - 8,
          align: TextAlign.right,
        );
        tp0.paint(canvas, Offset(plotL - tp0.width - 8, y0 - tp0.height / 2));

        // Right label: value (+ delta)
        final delta = v1 - v0;
        final deltaStr = config.showDelta
            ? ' (${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)})'
            : '';
        final lbl1 = '${v1.toStringAsFixed(1)}$deltaStr';
        final tp1 = textPainterCache.get(
          lbl1,
          theme.typography.axisLabelStyle.copyWith(color: color, fontSize: 9.5),
          maxWidth: labelW - 8,
        );
        tp1.paint(canvas, Offset(plotR + 8, y1 - tp1.height / 2));
      }
    }

    // Column axis lines
    canvas.drawLine(Offset(plotL, plotT - 4), Offset(plotL, plotB), axisPaint);
    canvas.drawLine(Offset(plotR, plotT - 4), Offset(plotR, plotB), axisPaint);
  }
}

// ═══════════════════════════════════════════════════════════
// 2. DUMBBELL CHART
// ═══════════════════════════════════════════════════════════
///
/// Horizontal dot-pair chart. Each category has two values connected
/// by a line, showing range or change.
///
/// JSON:
/// ```json
/// { "type":"dumbbell",
///   "categories":["Engineering","Sales","Marketing","Design"],
///   "series":[
///     {"name":"Min Salary","data":[65,55,50,60],"color":"#90CAF9"},
///     {"name":"Max Salary","data":[120,95,85,105],"color":"#1565C0"}
///   ]}
/// ```
