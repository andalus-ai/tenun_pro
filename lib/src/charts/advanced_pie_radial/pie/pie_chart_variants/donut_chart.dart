part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 1. DONUT CHART
// ═══════════════════════════════════════════════════════════════════════════
class DonutChartConfig extends BaseChartConfig {
  final List<PieSlice> slices;
  final double innerRadiusRatio;
  final String? centreLabel, centreSubLabel;
  final bool showLabels, showPercentage;
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  DonutChartConfig({
    required this.slices,
    this.theme = ChartTheme.light,
    this.innerRadiusRatio = 0.52,
    this.centreLabel,
    this.centreSubLabel,
    this.showLabels = true,
    this.showPercentage = true,
    this.padAngle = 0.02,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.donut, series: const []);

  @override
  Widget buildChart() => _DonutWidget(config: this);

  factory DonutChartConfig.fromJson(Map<String, dynamic> j) {
    List<PieSlice> slicesFromJson(Map<String, dynamic> j) =>
        ((j['series'] as List? ?? j['slices'] as List? ?? []).expand(
          (s) => s is Map<String, dynamic>
              ? ((s['data'] as List? ?? [s])
                    .whereType<Map<String, dynamic>>()
                    .map(PieSlice.fromJson))
              : <PieSlice>[],
        )).toList();
    return DonutChartConfig(
      slices: slicesFromJson(j),
      innerRadiusRatio: (j['innerRadiusRatio'] as num?)?.toDouble() ?? 0.52,
      centreLabel: j['centreLabel']?.toString(),
      centreSubLabel: j['centreSubLabel']?.toString(),
      showLabels: j['showLabels'] as bool? ?? true,
      showPercentage: j['showPercentage'] as bool? ?? true,
      padAngle: (j['padAngle'] as num?)?.toDouble() ?? 0.02,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
      legend: j['legend'] != null ? ChartLegend.fromJson(j['legend']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'donut',
    ..._pieConfigJson(this),
    'series': [_sliceSeries(slices)],
    'innerRadiusRatio': innerRadiusRatio,
    if (centreLabel != null) 'centreLabel': centreLabel,
    if (centreSubLabel != null) 'centreSubLabel': centreSubLabel,
    'showLabels': showLabels,
    'showPercentage': showPercentage,
    'padAngle': padAngle,
  };
}

class _DonutWidget extends StatefulWidget {
  final DonutChartConfig config;
  const _DonutWidget({required this.config});
  @override
  State<_DonutWidget> createState() => _DonutState();
}

class _DonutState extends State<_DonutWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  DonutChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    initPieAnim();
  }

  @override
  void dispose() {
    disposePieAnim();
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
                      // Basic hit-test: find which slice the pointer is over
                      final cx = sz.width / 2, cy = sz.height / 2;
                      final r = math.min(cx, cy) * 0.82;
                      final innerR = r * cfg.innerRadiusRatio;
                      final dx = e.localPosition.dx - cx,
                          dy = e.localPosition.dy - cy;
                      final dist = math.sqrt(dx * dx + dy * dy);
                      if (dist < innerR || dist > r) {
                        setState(() => hovSlice = -1);
                        return;
                      }
                      double angle = math.atan2(dy, dx);
                      if (angle < -math.pi / 2) angle += 2 * math.pi;
                      final total = cfg.slices.fold(0.0, (a, s) => a + s.value);
                      double start = -math.pi / 2;
                      for (int i = 0; i < cfg.slices.length; i++) {
                        final sweep = cfg.slices[i].value / total * 2 * math.pi;
                        if (angle >= start && angle < start + sweep) {
                          setState(() {
                            hovSlice = i;
                            hovPos = e.localPosition;
                          });
                          return;
                        }
                        start += sweep;
                      }
                      setState(() => hovSlice = -1);
                    },
                    onExit: (_) => setState(() => hovSlice = -1),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _DonutPainter(
                          cfg: cfg,
                          progress: pieAnim.value,
                          hovSlice: hovSlice,
                        ),
                      ),
                    ),
                  ),
                  if (hovSlice >= 0) _tooltip(sz),
                ],
              );
            },
          ),
        ),
        _buildLegend(),
      ],
    );
  }

  Widget _tooltip(Size sz) {
    final s = cfg.slices[hovSlice];
    final total = cfg.slices.fold(0.0, (a, sl) => a + sl.value);
    final pct = (s.value / total * 100).toStringAsFixed(1);
    double x = (hovPos.dx + 12).clamp(0.0, sz.width - 170.0);
    double y = (hovPos.dy - 56).clamp(0.0, sz.height - 70.0);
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
                  s.name,
                  style: const TextStyle(fontWeight: TenunFontWeight.bold),
                ),
                Text('${s.value.toStringAsFixed(1)}  ($pct%)'),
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
      spacing: 10,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: cfg.slices.asMap().entries.map((e) {
        final color = _sliceColor(e.value, e.key, cfg.theme);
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

class _DonutPainter extends ChartPainterBase {
  final DonutChartConfig cfg;
  final double progress;
  final int hovSlice;
  _DonutPainter({
    required this.cfg,
    required this.progress,
    required this.hovSlice,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _DonutPainter o) =>
      o.progress != progress || o.hovSlice != hovSlice;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.slices.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final r = math.min(cx, cy) * 0.82;
    final innerR = r * cfg.innerRadiusRatio;
    final total = cfg.slices.fold(0.0, (a, s) => a + s.value);
    if (total == 0) return;

    double start = -math.pi / 2;
    for (int i = 0; i < cfg.slices.length; i++) {
      final s = cfg.slices[i];
      final sweep = s.value / total * 2 * math.pi * progress;
      final isHov = i == hovSlice;
      final color = _sliceColor(s, i, theme);
      final explode = isHov ? 6.0 : 0.0;
      final midAngle = start + sweep / 2;
      final oc = Offset(
        cx + explode * math.cos(midAngle),
        cy + explode * math.sin(midAngle),
      );

      final path = _wedgePath(
        center: oc,
        innerR: innerR,
        outerR: r,
        startAngle: start + cfg.padAngle / 2,
        sweepAngle: sweep - cfg.padAngle,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = isHov ? Color.lerp(color, Colors.white, 0.18)! : color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = theme.backgroundColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..isAntiAlias = true,
      );

      // Label
      if (cfg.showLabels && sweep > 0.2) {
        final labelR = (innerR + r) / 2;
        final lx = oc.dx + labelR * math.cos(midAngle);
        final ly = oc.dy + labelR * math.sin(midAngle);
        final pctStr = cfg.showPercentage
            ? '${(s.value / total * 100).toStringAsFixed(0)}%'
            : s.name;
        final tp = textPainterCache.get(
          pctStr,
          (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
              .copyWith(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: TenunFontWeight.w600,
              ),
        );
        tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
      }
      start += sweep;
    }

    // Centre label
    if (cfg.centreLabel != null) {
      final tp = textPainterCache.get(
        cfg.centreLabel!,
        theme.typography.titleStyle.copyWith(
          color: theme.titleColor,
          fontSize: 16,
        ),
      );
      tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2 - 8));
    }
    if (cfg.centreSubLabel != null) {
      final tp = textPainterCache.get(
        cfg.centreSubLabel!,
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 10,
        ),
      );
      tp.paint(canvas, Offset(cx - tp.width / 2, cy + 8));
    }
  }
}
