import 'dart:math' as math;

import 'package:flutter/material.dart';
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

class DumbbellChartConfig extends BaseChartConfig {
  final List<String> categories;
  final bool showValues;
  final double dotRadius;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  DumbbellChartConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.showValues = true,
    this.dotRadius = 7.0,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.dumbbell);

  @override
  Widget buildChart() => DumbbellChartWidget(config: this);

  factory DumbbellChartConfig.fromJson(Map<String, dynamic> json) {
    final cats = (json['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (json['series'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Series.fromJson)
        .toList();
    return DumbbellChartConfig(
      categories: cats,
      series: s,
      showValues: json['showValues'] as bool? ?? true,
      dotRadius: (json['dotRadius'] as num?)?.toDouble() ?? 7.0,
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
    'showValues': showValues,
    'dotRadius': dotRadius,
  };
}

class DumbbellChartWidget extends StatefulWidget {
  final DumbbellChartConfig config;
  const DumbbellChartWidget({super.key, required this.config});
  @override
  State<DumbbellChartWidget> createState() => _DumbbellState();
}

class _DumbbellState extends State<DumbbellChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  int _hovCat = -1;
  Offset _hoverPos = Offset.zero;
  DumbbellChartConfig get cfg => widget.config;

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
  void didUpdateWidget(DumbbellChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(widget.config).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _hovCat = -1;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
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
          child: LayoutBuilder(
            builder: (ctx, con) {
              final sz = Size(con.maxWidth, con.maxHeight);
              return Stack(
                children: [
                  MouseRegion(
                    onHover: (e) {
                      final sp = cfg.theme.spacing;
                      final n = cfg.categories.length;
                      if (n == 0) return;
                      final rowH =
                          (sz.height -
                              sp.chartPaddingTop -
                              sp.chartPaddingBottom) /
                          n;
                      final ci =
                          ((e.localPosition.dy - sp.chartPaddingTop) / rowH)
                              .floor()
                              .clamp(0, n - 1);
                      setState(() {
                        _hovCat = ci;
                        _hoverPos = e.localPosition;
                      });
                    },
                    onExit: (_) => setState(() => _hovCat = -1),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _DumbbellPainter(
                          config: cfg,
                          progress: _anim.value,
                          hovCat: _hovCat,
                          dataSignature: _dataSignature,
                        ),
                      ),
                    ),
                  ),
                  if (_hovCat >= 0) _buildTooltip(sz),
                ],
              );
            },
          ),
        ),
        _buildLegend(),
      ],
    );
  }

  Widget _buildTooltip(Size sz) {
    double x = (_hoverPos.dx + 12).clamp(0, sz.width - 200.0);
    double y = (_hoverPos.dy - 70).clamp(0, sz.height - 90.0);
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: cfg.theme.tooltipBackgroundColor,
            borderRadius: BorderRadius.circular(7),
          ),
          child: DefaultTextStyle(
            style: cfg.theme.typography.tooltipStyle.copyWith(
              color: cfg.theme.tooltipTextColor,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _hovCat < cfg.categories.length
                      ? cfg.categories[_hovCat]
                      : '',
                  style: const TextStyle(fontWeight: TenunFontWeight.bold),
                ),
                ...cfg.series.asMap().entries.map((e) {
                  final d = e.value.data;
                  if (d == null || _hovCat >= d.length) return const SizedBox();
                  final v = (d[_hovCat] as num).toDouble();
                  return Text(
                    '${e.value.name ?? 'Series ${e.key + 1}'}: ${v.toStringAsFixed(1)}',
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() {
    if (cfg.series.length < 2) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        spacing: 14,
        alignment: WrapAlignment.center,
        children: cfg.series.asMap().entries.map((e) {
          final color = cfg.theme.seriesColor(
            e.key,
            explicitColor: e.value.color,
          );
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                e.value.name ?? 'Series ${e.key + 1}',
                style: cfg.theme.typography.legendStyle.copyWith(
                  color: cfg.theme.legendTextColor,
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _DumbbellPainter extends ChartPainterBase {
  final DumbbellChartConfig config;
  final double progress;
  final int hovCat;
  final String dataSignature;
  _DumbbellPainter({
    required this.config,
    required this.progress,
    required this.hovCat,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _DumbbellPainter old) =>
      old.progress != progress ||
      old.hovCat != hovCat ||
      old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = config.categories.length;
    if (n == 0 || config.series.length < 2) return;
    final sp = theme.spacing;

    // X range from all series combined
    final allVals = <double>[];
    for (final s in config.series) {
      for (final v in s.data ?? []) {
        allVals.add((v as num).toDouble());
      }
    }
    if (allVals.isEmpty) return;
    final xMin = allVals.reduce(math.min);
    final xMax = allVals.reduce(math.max);
    final xPad = (xMax - xMin) * 0.08 + 0.001;

    const catLabelW = 90.0;
    final plotL = sp.chartPaddingLeft + catLabelW;
    final plotR = size.width - sp.chartPaddingRight - 40;
    final plotT = sp.chartPaddingTop;
    final plotB = size.height - sp.chartPaddingBottom;
    final rowH = (plotB - plotT) / n;

    double toX(double v) =>
        plotL +
        ((v - (xMin - xPad)) / ((xMax + xPad) - (xMin - xPad))) *
            (plotR - plotL) *
            progress;

    // X axis ticks
    final xTicks = ChartDataProcessor.niceYTicks(xMin, xMax);
    for (final t in xTicks) {
      final x =
          plotL +
          ((t - (xMin - xPad)) / ((xMax + xPad) - (xMin - xPad))) *
              (plotR - plotL);
      canvas.drawLine(
        Offset(x, plotT),
        Offset(x, plotB),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        t.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, plotB + 2));
    }

    for (int ci = 0; ci < n; ci++) {
      final cy = plotT + (ci + 0.5) * rowH;
      final isHov = ci == hovCat;

      // Category label
      final lbl = textPainterCache.get(
        config.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: isHov ? theme.titleColor : theme.axisLabelColor,
          fontSize: 10,
          fontWeight: isHov ? TenunFontWeight.w600 : TenunFontWeight.normal,
        ),
        maxWidth: catLabelW - 8,
        align: TextAlign.right,
      );
      lbl.paint(canvas, Offset(plotL - lbl.width - 10, cy - lbl.height / 2));

      // Values from all series for this category
      final vals = <({double v, Color color, String name})>[];
      for (int si = 0; si < config.series.length; si++) {
        final d = config.series[si].data;
        if (d != null && ci < d.length) {
          vals.add((
            v: (d[ci] as num).toDouble(),
            color: theme.seriesColor(
              si,
              explicitColor: config.series[si].color,
            ),
            name: config.series[si].name ?? 'S${si + 1}',
          ));
        }
      }
      if (vals.length < 2) continue;

      // Sort by value so the connecting line is always low→high
      vals.sort((a, b) => a.v.compareTo(b.v));
      final x0 = toX(vals.first.v);
      final x1 = toX(vals.last.v);

      // Connector line
      canvas.drawLine(
        Offset(x0, cy),
        Offset(x1, cy),
        paintCache.stroke(
          theme.gridColor.withValues(alpha: 0.6),
          isHov ? 2.5 : 1.5,
        ),
      );

      // Dots and labels
      for (final item in vals) {
        final x = toX(item.v);
        final r = isHov ? config.dotRadius + 2 : config.dotRadius;
        canvas.drawCircle(
          Offset(x, cy),
          r,
          Paint()
            ..color = item.color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          Offset(x, cy),
          r,
          paintCache.stroke(Colors.white, 1.5),
        );

        if (config.showValues && isHov) {
          final vtp = textPainterCache.get(
            item.v.toStringAsFixed(1),
            theme.typography.axisLabelStyle.copyWith(
              color: item.color,
              fontSize: 9,
              fontWeight: TenunFontWeight.w600,
            ),
          );
          vtp.paint(canvas, Offset(x - vtp.width / 2, cy - r - vtp.height - 1));
        }
      }
    }
    canvas.drawLine(Offset(plotL, plotT), Offset(plotL, plotB), axisPaint);
    canvas.drawLine(Offset(plotL, plotB), Offset(plotR, plotB), axisPaint);
  }
}

// ═══════════════════════════════════════════════════════════
// 3. AREA BUMP CHART  (ranking over time)
// ═══════════════════════════════════════════════════════════
///
/// Visualises how series rankings change over time using smooth
/// filled bands. Lower rank number = higher position on chart.
///
/// JSON:
/// ```json
/// { "type":"areaBump",
///   "periods":["Q1","Q2","Q3","Q4"],
///   "series":[
///     {"name":"Product A","ranks":[1,2,1,1]},
///     {"name":"Product B","ranks":[2,1,3,2]},
///     {"name":"Product C","ranks":[3,3,2,3]}
///   ]}
/// ```
