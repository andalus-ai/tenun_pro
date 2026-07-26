import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_signature.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

class AreaBumpSeries {
  final String name;
  final List<int> ranks; // rank at each period (1 = top)
  final String? color;
  const AreaBumpSeries({required this.name, required this.ranks, this.color});

  factory AreaBumpSeries.fromJson(Map<String, dynamic> j) => AreaBumpSeries(
    name: j['name']?.toString() ?? '',
    ranks: (j['ranks'] as List? ?? [])
        .map<int>((v) => (v as num).toInt())
        .toList(),
    color: j['color']?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'ranks': ranks,
    if (color != null) 'color': color,
  };
}

class AreaBumpChartConfig extends BaseChartConfig {
  final List<String> periods;
  final List<AreaBumpSeries> bumps;
  final double bandOpacity;
  final double smoothing; // 0=straight, 1=fully smooth
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  AreaBumpChartConfig({
    required this.periods,
    required this.bumps,
    this.theme = ChartTheme.light,
    this.bandOpacity = 0.72,
    this.smoothing = 0.4,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.areaBump, series: const []);

  @override
  Widget buildChart() => AreaBumpChartWidget(config: this);

  factory AreaBumpChartConfig.fromJson(Map<String, dynamic> json) {
    final periods = (json['periods'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final bumps = (json['series'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(AreaBumpSeries.fromJson)
        .toList();
    return AreaBumpChartConfig(
      periods: periods,
      bumps: bumps,
      bandOpacity: (json['bandOpacity'] as num?)?.toDouble() ?? 0.72,
      smoothing: (json['smoothing'] as num?)?.toDouble() ?? 0.4,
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
    'periods': periods,
    'series': bumps.map((bump) => bump.toJson()).toList(),
    'bandOpacity': bandOpacity,
    'smoothing': smoothing,
  };
}

class AreaBumpChartWidget extends StatefulWidget {
  final AreaBumpChartConfig config;
  const AreaBumpChartWidget({super.key, required this.config});
  @override
  State<AreaBumpChartWidget> createState() => _AreaBumpState();
}

class _AreaBumpState extends State<AreaBumpChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  int _hovSeries = -1;
  Offset _hoverPos = Offset.zero;
  AreaBumpChartConfig get cfg => widget.config;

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
  void didUpdateWidget(AreaBumpChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(widget.config).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _hovSeries = -1;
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
                      final np = cfg.periods.length;
                      if (np < 2) return;
                      final plotL = sp.chartPaddingLeft + 8.0;
                      final plotR = sz.width - sp.chartPaddingRight - 8.0;
                      final colW = (plotR - plotL) / (np - 1);
                      final ci = ((e.localPosition.dx - plotL) / colW)
                          .round()
                          .clamp(0, np - 1);
                      // Find which band the y is in
                      final maxRank = cfg.bumps
                          .map(
                            (b) => b.ranks.isNotEmpty
                                ? b.ranks.reduce(math.max)
                                : 0,
                          )
                          .fold(0, math.max);
                      if (maxRank == 0) return;
                      final plotT = sp.chartPaddingTop.toDouble();
                      final plotB = sz.height - sp.chartPaddingBottom;
                      final rowH = (plotB - plotT) / (maxRank + 1);
                      final rankAtX = ci < e.localPosition.dx
                          ? ((e.localPosition.dy - plotT) / rowH).round().clamp(
                              1,
                              maxRank,
                            )
                          : 1;
                      // Find series whose rank at ci matches
                      int hov = -1;
                      for (int si = 0; si < cfg.bumps.length; si++) {
                        final b = cfg.bumps[si];
                        if (ci < b.ranks.length && b.ranks[ci] == rankAtX) {
                          hov = si;
                          break;
                        }
                      }
                      setState(() {
                        _hovSeries = hov;
                        _hoverPos = e.localPosition;
                      });
                    },
                    onExit: (_) => setState(() => _hovSeries = -1),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _AreaBumpPainter(
                          config: cfg,
                          progress: _anim.value,
                          hovSeries: _hovSeries,
                          dataSignature: _dataSignature,
                        ),
                      ),
                    ),
                  ),
                  if (_hovSeries >= 0) _buildTooltip(sz),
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
    final b = cfg.bumps[_hovSeries];
    double x = (_hoverPos.dx + 12).clamp(0, sz.width - 180.0);
    double y = (_hoverPos.dy - 60).clamp(0, sz.height - 80.0);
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
                  b.name,
                  style: const TextStyle(fontWeight: TenunFontWeight.bold),
                ),
                Text('Ranks: ${b.ranks.join(' → ')}'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(
      spacing: 12,
      alignment: WrapAlignment.center,
      children: cfg.bumps.asMap().entries.map((e) {
        final color = cfg.theme.seriesColor(
          e.key,
          explicitColor: e.value.color,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 8,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              e.value.name,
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

class _AreaBumpPainter extends ChartPainterBase {
  final AreaBumpChartConfig config;
  final double progress;
  final int hovSeries;
  final String dataSignature;
  _AreaBumpPainter({
    required this.config,
    required this.progress,
    required this.hovSeries,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _AreaBumpPainter old) =>
      old.progress != progress ||
      old.hovSeries != hovSeries ||
      old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final np = config.periods.length;
    if (np < 2 || config.bumps.isEmpty) return;
    final sp = theme.spacing;

    final maxRank = config.bumps
        .expand((b) => b.ranks)
        .fold(0, (a, b) => a > b ? a : b);
    if (maxRank == 0) return;

    const labelW = 8.0;
    final plotL = sp.chartPaddingLeft + labelW;
    final plotR = size.width - sp.chartPaddingRight - labelW;
    final plotT = sp.chartPaddingTop.toDouble();
    final plotB = size.height - sp.chartPaddingBottom;
    final colW = (plotR - plotL) / (np - 1);
    // row height: divide plot into (maxRank+1) slots with padding
    final rowH = (plotB - plotT) / (maxRank + 1);
    final bandH = rowH * 0.65;

    // rankY: centre Y for a given rank
    double rankY(int rank) => plotT + rank * rowH;

    // Period labels along x
    for (int pi = 0; pi < np; pi++) {
      final x = plotL + pi * colW;
      final tp = textPainterCache.get(
        config.periods[pi],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, plotB + 3));
      canvas.drawLine(
        Offset(x, plotT),
        Offset(x, plotB),
        paintCache.stroke(theme.gridColor.withValues(alpha: 0.4), 0.5),
      );
    }

    // Draw series bands back-to-front (hovered last)
    final order = List.generate(config.bumps.length, (i) => i)
      ..sort(
        (a, b) => a == hovSeries
            ? 1
            : b == hovSeries
            ? -1
            : 0,
      );

    for (final si in order) {
      final b = config.bumps[si];
      if (b.ranks.length < np) continue;
      final isHov = si == hovSeries;
      final color = theme.seriesColor(si, explicitColor: b.color);
      final alpha = isHov ? 1.0 : (hovSeries >= 0 ? 0.35 : 1.0);

      // Build cubic bezier band path through ranks
      // Upper edge (rank - bandH/2 animated) and lower edge (rank + bandH/2)
      final topPts = <Offset>[];
      final botPts = <Offset>[];
      for (int pi = 0; pi < np; pi++) {
        final x = plotL + pi * colW;
        final rank = b.ranks[pi];
        final ry = rankY(rank);
        final actualY = plotT + (ry - plotT) * progress;
        topPts.add(Offset(x, actualY - bandH / 2 * progress));
        botPts.add(Offset(x, actualY + bandH / 2 * progress));
      }

      // Build smooth path
      Path buildSmooth(List<Offset> pts, {bool reverse = false}) {
        final path = Path();
        if (pts.isEmpty) return path;
        path.moveTo(pts.first.dx, pts.first.dy);
        for (int i = 0; i < pts.length - 1; i++) {
          final p0 = pts[i], p1 = pts[i + 1];
          final ctrl = colW * config.smoothing;
          path.cubicTo(p0.dx + ctrl, p0.dy, p1.dx - ctrl, p1.dy, p1.dx, p1.dy);
        }
        return path;
      }

      final topPath = buildSmooth(topPts);

      // Band = top path forward + bottom path backward, closed
      final bandPath = Path()..addPath(topPath, Offset.zero);
      for (int i = botPts.length - 1; i >= 0; i--) {
        if (i == botPts.length - 1) {
          bandPath.lineTo(botPts[i].dx, botPts[i].dy);
        } else {
          final p0 = botPts[i + 1], p1 = botPts[i];
          final ctrl = colW * config.smoothing;
          bandPath.cubicTo(
            p0.dx - ctrl,
            p0.dy,
            p1.dx + ctrl,
            p1.dy,
            p1.dx,
            p1.dy,
          );
        }
      }
      bandPath.close();

      canvas.drawPath(
        bandPath,
        Paint()
          ..color = color.withValues(
            alpha: (config.bandOpacity * alpha).clamp(0.0, 1.0),
          )
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      // Stroke centre line
      final centrePath = buildSmooth(
        List.generate(np, (pi) {
          final x = plotL + pi * colW;
          final ry = plotT + rankY(b.ranks[pi]) * progress;
          return Offset(x, ry * progress + plotT * (1 - progress));
        }),
      );
      canvas.drawPath(
        centrePath,
        paintCache.stroke(
          color.withValues(alpha: alpha.clamp(0.0, 1.0)),
          isHov ? 2.5 : 1.5,
        ),
      );

      // Rank dots
      for (int pi = 0; pi < np; pi++) {
        canvas.drawCircle(
          topPts[pi].translate(0, bandH / 2 * progress),
          isHov ? 5.0 : 3.5,
          Paint()
            ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }

      // Series name label at last column
      if (isHov || hovSeries < 0) {
        final lastX = plotL + (np - 1) * colW;
        final lastY =
            plotT + rankY(b.ranks[np - 1]) * progress + plotT * (1 - progress);
        final tp = textPainterCache.get(
          b.name,
          theme.typography.axisLabelStyle.copyWith(
            color: color,
            fontSize: 9.5,
            fontWeight: TenunFontWeight.w600,
          ),
          maxWidth: labelW + 60,
        );
        tp.paint(canvas, Offset(lastX + 8, lastY - tp.height / 2));
      }
    }
  }
}
