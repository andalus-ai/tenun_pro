part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 1. BAR WITH BACKGROUND TRACK
// ═══════════════════════════════════════════════════════════════════════════
/// A vertical bar chart where each bar sits inside a full-height translucent
/// background track, making it easier to read proportions.
///
/// JSON:
/// ```json
/// { "type": "barBackground", "trackOpacity": 0.12,
///   "categories": ["Mon","Tue","Wed","Thu","Fri"],
///   "series": [{ "name": "Sales", "data": [120,200,150,80,70] }] }
/// ```
class BarBackgroundChartConfig extends BaseChartConfig {
  final List<String> categories;
  final double trackOpacity;
  final double barWidthRatio;
  final bool showValues;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarBackgroundChartConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.trackOpacity = 0.12,
    this.barWidthRatio = 0.55,
    this.showValues = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barBackground);

  @override
  Widget buildChart() => _SimpleBarWidget(config: this);

  factory BarBackgroundChartConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarBackgroundChartConfig(
      categories: cats,
      series: s,
      trackOpacity: _readDouble(j['trackOpacity'], 0.12),
      barWidthRatio: _readDouble(j['barWidthRatio'], 0.55),
      showValues: j['showValues'] as bool? ?? true,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
      legend: j['legend'] != null ? ChartLegend.fromJson(j['legend']) : null,
      toolbox: j['toolbox'] != null
          ? ChartToolbox.fromJson(j['toolbox'])
          : null,
      grid: j['grid'] != null ? GridData.fromJson(j['grid']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    'categories': categories,
    'trackOpacity': trackOpacity,
    'barWidthRatio': barWidthRatio,
    'showValues': showValues,
  };
}

class _SimpleBarWidget extends StatefulWidget {
  final BarBackgroundChartConfig config;
  const _SimpleBarWidget({required this.config});
  @override
  State<_SimpleBarWidget> createState() => _SimpleBarState();
}

class _SimpleBarState extends State<_SimpleBarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  int _hovIdx = -1;
  Offset _hovPos = Offset.zero;
  late String _dataSignature;

  BarBackgroundChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_SimpleBarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _hovIdx = -1;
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
                      final n = cfg.categories.length;
                      if (n == 0) return;
                      final slotW = (sz.width - 80.0) / n;
                      final idx = ((e.localPosition.dx - 40) / slotW)
                          .floor()
                          .clamp(0, n - 1);
                      setState(() {
                        _hovIdx = idx;
                        _hovPos = e.localPosition;
                      });
                    },
                    onExit: (_) => setState(() => _hovIdx = -1),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _BarBgPainter(
                          cfg: cfg,
                          progress: _anim.value,
                          hovIdx: _hovIdx,
                          dataSignature: _dataSignature,
                        ),
                      ),
                    ),
                  ),
                  if (_hovIdx >= 0) _tooltip(sz),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tooltip(Size sz) {
    final rows = cfg.series
        .where((s) {
          final d = s.data;
          return d != null && _hovIdx < d.length;
        })
        .map(
          (s) =>
              '${s.name ?? ''}: ${(s.data![_hovIdx] as num).toDouble().toStringAsFixed(1)}',
        );
    double x = (_hovPos.dx + 12).clamp(0.0, sz.width - 160.0);
    double y = (_hovPos.dy - 60).clamp(0.0, sz.height - 80.0);
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: cfg.theme.tooltipBackgroundColor,
            borderRadius: BorderRadius.circular(7),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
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
                  _hovIdx < cfg.categories.length
                      ? cfg.categories[_hovIdx]
                      : '',
                  style: TextStyle(
                    fontWeight: (TenunFontWeight.bold as TenunFontWeight?),
                  ),
                ),
                ...rows.map((r) => Text(r)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarBgPainter extends ChartPainterBase {
  final BarBackgroundChartConfig cfg;
  final double progress;
  final int hovIdx;
  final String dataSignature;
  _BarBgPainter({
    required this.cfg,
    required this.progress,
    required this.hovIdx,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarBgPainter o) =>
      o.progress != progress ||
      o.hovIdx != hovIdx ||
      o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    const padL = 48.0, padR = 12.0, padT = 24.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final slotW = plotW / n;
    final barW = slotW * cfg.barWidthRatio;

    // Max value across all series for Y scale
    double maxVal = 0;
    for (final s in cfg.series) {
      for (final v in s.data ?? []) {
        final d = (v as num).toDouble();
        if (d > maxVal) maxVal = d;
      }
    }
    if (maxVal == 0) return;
    maxVal *= 1.1;

    double toY(double v) => padT + plotH * (1 - v / maxVal * progress);

    // Y axis ticks
    final ticks = ChartDataProcessor.niceYTicks(0, maxVal / 1.1);
    for (final t in ticks) {
      final y = padT + plotH * (1 - t / maxVal);
      canvas.drawLine(
        Offset(padL, y),
        Offset(padL + plotW, y),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        t.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
        align: TextAlign.right,
        maxWidth: 40,
      );
      tp.paint(canvas, Offset(padL - tp.width - 4, y - tp.height / 2));
    }

    final nseries = cfg.series.length;
    final groupBarW = barW / nseries;

    for (int ci = 0; ci < n; ci++) {
      final cx = padL + (ci + 0.5) * slotW;
      final isHov = ci == hovIdx;

      for (int si = 0; si < nseries; si++) {
        final s = cfg.series[si];
        final d = s.data;
        if (d == null || ci >= d.length) continue;
        final color = theme.seriesColor(si, explicitColor: s.color);

        final barX = cx - barW / 2 + si * groupBarW;

        // Background track
        canvas.drawRect(
          Rect.fromLTWH(barX, padT, groupBarW - 2, plotH),
          Paint()
            ..color = color.withValues(alpha: cfg.trackOpacity)
            ..style = PaintingStyle.fill,
        );

        // Actual bar
        final val = (d[ci] as num).toDouble();
        final y = toY(val);
        final barRect = Rect.fromLTWH(barX, y, groupBarW - 2, padT + plotH - y);
        _drawRoundedTopRect(
          canvas,
          barRect,
          3,
          Paint()
            ..color = isHov ? color.withValues(alpha: cfg.trackOpacity) : color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

        // Value label
        if (cfg.showValues) {
          final tp = textPainterCache.get(
            val.toStringAsFixed(0),
            (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
                .copyWith(color: theme.titleColor, fontSize: 9),
          );
          tp.paint(
            canvas,
            Offset(
              barX + (groupBarW - 2) / 2 - tp.width / 2,
              y - tp.height - 2,
            ),
          );
        }
      }

      // Category label
      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      lbl.paint(canvas, Offset(cx - lbl.width / 2, padT + plotH + 4));
    }

    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(Offset(padL, padT), Offset(padL, padT + plotH), axisPaint);
  }
}
