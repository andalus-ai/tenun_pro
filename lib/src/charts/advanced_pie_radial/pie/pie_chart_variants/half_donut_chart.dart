part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 2. HALF DONUT  (180° semicircle)
// ═══════════════════════════════════════════════════════════════════════════
class HalfDonutChartConfig extends BaseChartConfig {
  final List<PieSlice> slices;
  final double innerRadiusRatio;
  final String? centreLabel;
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  HalfDonutChartConfig({
    required this.slices,
    this.theme = ChartTheme.light,
    this.innerRadiusRatio = 0.55,
    this.centreLabel,
    this.padAngle = 0.03,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.halfDonut, series: const []);

  @override
  Widget buildChart() => _HalfDonutWidget(config: this);

  factory HalfDonutChartConfig.fromJson(Map<String, dynamic> j) {
    final slices =
        (j['slices'] as List? ??
                (j['series'] as List? ?? [])
                    .expand((s) => (s is Map ? s['data'] as List? ?? [] : []))
                    .toList())
            .whereType<Map<String, dynamic>>()
            .map(PieSlice.fromJson)
            .toList();
    return HalfDonutChartConfig(
      slices: slices,
      innerRadiusRatio: (j['innerRadiusRatio'] as num?)?.toDouble() ?? 0.55,
      centreLabel: j['centreLabel']?.toString(),
      padAngle: (j['padAngle'] as num?)?.toDouble() ?? 0.03,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
      legend: j['legend'] != null ? ChartLegend.fromJson(j['legend']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'halfDonut',
    ..._pieConfigJson(this),
    'series': [_sliceSeries(slices)],
    'innerRadiusRatio': innerRadiusRatio,
    if (centreLabel != null) 'centreLabel': centreLabel,
    'padAngle': padAngle,
  };
}

class _HalfDonutWidget extends StatefulWidget {
  final HalfDonutChartConfig config;
  const _HalfDonutWidget({required this.config});
  @override
  State<_HalfDonutWidget> createState() => _HalfDonutState();
}

class _HalfDonutState extends State<_HalfDonutWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  HalfDonutChartConfig get cfg => widget.config;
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
            painter: _HalfDonutPainter(
              cfg: cfg,
              progress: pieAnim.value,
              hovSlice: hovSlice,
            ),
          ),
        ),
      ),
      _buildLegend(),
    ],
  );

  Widget _buildLegend() => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Wrap(
      spacing: 10,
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

class _HalfDonutPainter extends ChartPainterBase {
  final HalfDonutChartConfig cfg;
  final double progress;
  final int hovSlice;
  _HalfDonutPainter({
    required this.cfg,
    required this.progress,
    required this.hovSlice,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _HalfDonutPainter o) =>
      o.progress != progress || o.hovSlice != hovSlice;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.slices.isEmpty) return;
    final cx = size.width / 2;
    // Position the centre near the bottom 2/3 of the canvas for half-circle
    final cy = size.height * 0.72;
    final r = math.min(cx * 0.9, cy * 0.88);
    final innerR = r * cfg.innerRadiusRatio;
    final total = cfg.slices.fold(0.0, (a, s) => a + s.value);
    if (total == 0) return;

    // Half donut: spans from π (left) to 0 (right), i.e. the top half
    double start = math.pi; // start at 9 o'clock (left)
    for (int i = 0; i < cfg.slices.length; i++) {
      final s = cfg.slices[i];
      final sweep =
          -(s.value /
              total *
              math.pi *
              progress); // negative = counter-clockwise
      final isHov = i == hovSlice;
      final color = _sliceColor(s, i, theme);
      final midAngle = start + sweep / 2;
      final explode = isHov ? 5.0 : 0.0;
      final oc = Offset(
        cx + explode * math.cos(midAngle),
        cy + explode * math.sin(midAngle),
      );

      final path = _wedgePath(
        center: oc,
        innerR: innerR,
        outerR: r,
        startAngle: start - cfg.padAngle / 2,
        sweepAngle: sweep + cfg.padAngle,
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

      // Label outside
      if (sweep.abs() > 0.15) {
        final labelR = r + 16;
        final lx = oc.dx + labelR * math.cos(midAngle);
        final ly = oc.dy + labelR * math.sin(midAngle);
        final pct = '${(s.value / total * 100).toStringAsFixed(0)}%';
        final tp = textPainterCache.get(
          pct,
          theme.typography.axisLabelStyle.copyWith(
            color: color,
            fontSize: 9.5,
            fontWeight: TenunFontWeight.w600,
          ),
        );
        tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
      }
      start += sweep;
    }

    // Centre label at the flat edge
    if (cfg.centreLabel != null) {
      final tp = textPainterCache.get(
        cfg.centreLabel!,
        theme.typography.titleStyle.copyWith(
          color: theme.titleColor,
          fontSize: 15,
        ),
      );
      tp.paint(canvas, Offset(cx - tp.width / 2, cy + innerR / 2 - tp.height));
    }
  }
}
