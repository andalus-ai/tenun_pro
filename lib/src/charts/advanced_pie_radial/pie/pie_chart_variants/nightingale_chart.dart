part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 4. NIGHTINGALE / ROSE CHART
// ═══════════════════════════════════════════════════════════════════════════
/// Each slice has equal angle; radius encodes value (like a polar bar chart).
/// Two modes: 'radius' (proportional radius) and 'area' (proportional area).
class NightingaleChartConfig extends BaseChartConfig {
  final List<PieSlice> slices;
  final String mode; // 'radius' | 'area'
  final double innerRadiusRatio;
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  NightingaleChartConfig({
    required this.slices,
    this.theme = ChartTheme.light,
    this.mode = 'radius',
    this.innerRadiusRatio = 0.15,
    this.padAngle = 0.03,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.nightingale, series: const []);

  @override
  Widget buildChart() => _NightingaleWidget(config: this);

  factory NightingaleChartConfig.fromJson(Map<String, dynamic> j) {
    final slices =
        (j['slices'] as List? ??
                (j['series'] as List? ?? [])
                    .expand((s) => (s is Map ? s['data'] as List? ?? [] : []))
                    .toList())
            .whereType<Map<String, dynamic>>()
            .map(PieSlice.fromJson)
            .toList();
    return NightingaleChartConfig(
      slices: slices,
      mode: j['mode']?.toString() ?? 'radius',
      innerRadiusRatio: (j['innerRadiusRatio'] as num?)?.toDouble() ?? 0.15,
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
    'type': 'nightingale',
    ..._pieConfigJson(this),
    'series': [_sliceSeries(slices)],
    'mode': mode,
    'innerRadiusRatio': innerRadiusRatio,
    'padAngle': padAngle,
  };
}

class _NightingaleWidget extends StatefulWidget {
  final NightingaleChartConfig config;
  const _NightingaleWidget({required this.config});
  @override
  State<_NightingaleWidget> createState() => _NightState();
}

class _NightState extends State<_NightingaleWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  NightingaleChartConfig get cfg => widget.config;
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
            painter: _NightPainter(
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

class _NightPainter extends ChartPainterBase {
  final NightingaleChartConfig cfg;
  final double progress;
  final int hovSlice;
  _NightPainter({
    required this.cfg,
    required this.progress,
    required this.hovSlice,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _NightPainter o) =>
      o.progress != progress || o.hovSlice != hovSlice;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.slices.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final maxR = math.min(cx, cy) * 0.82;
    final innerR = maxR * cfg.innerRadiusRatio;
    final n = cfg.slices.length;
    final sliceAngle = 2 * math.pi / n;
    final maxVal = cfg.slices.map((s) => s.value).reduce(math.max);
    if (maxVal == 0) return;

    for (int i = 0; i < n; i++) {
      final s = cfg.slices[i];
      final isHov = i == hovSlice;
      final color = _sliceColor(s, i, theme);
      final normVal = s.value / maxVal;
      final outerR = cfg.mode == 'area'
          ? innerR + (maxR - innerR) * math.sqrt(normVal) * progress
          : innerR + (maxR - innerR) * normVal * progress;
      final startAngle = -math.pi / 2 + i * sliceAngle + cfg.padAngle / 2;
      final sweep = sliceAngle - cfg.padAngle;

      final path = _wedgePath(
        center: Offset(cx, cy),
        innerR: innerR,
        outerR: outerR,
        startAngle: startAngle,
        sweepAngle: sweep,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = isHov ? Color.lerp(color, Colors.white, 0.2)! : color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      // Name label at outer tip
      final midAngle = startAngle + sweep / 2;
      final lr = outerR + 12;
      final lx = cx + lr * math.cos(midAngle);
      final ly = cy + lr * math.sin(midAngle);
      final tp = textPainterCache.get(
        s.name,
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 8.5,
        ),
      );
      tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
    }
  }
}
