part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 3. PIE WITH PAD ANGLE  (configurable gap between slices)
// ═══════════════════════════════════════════════════════════════════════════
class PaddedPieChartConfig extends BaseChartConfig {
  final List<PieSlice> slices;
  final double padAngle; // radians between slices (try 0.04–0.12)
  final bool showLabels, showPercentage;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  PaddedPieChartConfig({
    required this.slices,
    this.theme = ChartTheme.light,
    this.padAngle = 0.06,
    this.showLabels = true,
    this.showPercentage = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.paddedPie, series: const []);

  @override
  Widget buildChart() => _PaddedPieWidget(config: this);

  factory PaddedPieChartConfig.fromJson(Map<String, dynamic> j) {
    final slices =
        (j['slices'] as List? ??
                (j['series'] as List? ?? [])
                    .expand((s) => (s is Map ? s['data'] as List? ?? [] : []))
                    .toList())
            .whereType<Map<String, dynamic>>()
            .map(PieSlice.fromJson)
            .toList();
    return PaddedPieChartConfig(
      slices: slices,
      padAngle: (j['padAngle'] as num?)?.toDouble() ?? 0.06,
      showLabels: j['showLabels'] as bool? ?? true,
      showPercentage: j['showPercentage'] as bool? ?? true,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'paddedPie',
    ..._pieConfigJson(this),
    'series': [_sliceSeries(slices)],
    'padAngle': padAngle,
    'showLabels': showLabels,
    'showPercentage': showPercentage,
  };
}

class _PaddedPieWidget extends StatefulWidget {
  final PaddedPieChartConfig config;
  const _PaddedPieWidget({required this.config});
  @override
  State<_PaddedPieWidget> createState() => _PaddedPieState();
}

class _PaddedPieState extends State<_PaddedPieWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  PaddedPieChartConfig get cfg => widget.config;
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
            painter: _PaddedPiePainter(cfg: cfg, progress: pieAnim.value),
          ),
        ),
      ),
    ],
  );
}

class _PaddedPiePainter extends ChartPainterBase {
  final PaddedPieChartConfig cfg;
  final double progress;
  _PaddedPiePainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _PaddedPiePainter o) =>
      o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.slices.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final r = math.min(cx, cy) * 0.78;
    final total = cfg.slices.fold(0.0, (a, s) => a + s.value);
    if (total == 0) return;

    double start = -math.pi / 2;
    for (int i = 0; i < cfg.slices.length; i++) {
      final s = cfg.slices[i];
      final sweep = s.value / total * 2 * math.pi * progress;
      final color = _sliceColor(s, i, theme);
      final midAngle = start + sweep / 2;

      final path = _wedgePath(
        center: Offset(cx, cy),
        innerR: 0,
        outerR: r,
        startAngle: start + cfg.padAngle / 2,
        sweepAngle: sweep - cfg.padAngle,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      if (cfg.showLabels && sweep > 0.25) {
        final labelR = r * 0.65;
        final lx = cx + labelR * math.cos(midAngle);
        final ly = cy + labelR * math.sin(midAngle);
        final pct = cfg.showPercentage
            ? '${(s.value / total * 100).toStringAsFixed(0)}%'
            : s.name;
        final tp = textPainterCache.get(
          pct,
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
  }
}
