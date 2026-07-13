part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 5. NESTED PIE  (concentric rings)
// ═══════════════════════════════════════════════════════════════════════════
class PieRing {
  final String name;
  final List<PieSlice> slices;
  const PieRing({required this.name, required this.slices});
  factory PieRing.fromJson(Map<String, dynamic> j) => PieRing(
    name: j['name']?.toString() ?? '',
    slices: (j['slices'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PieSlice.fromJson)
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'slices': slices.map((slice) => slice.toJson()).toList(),
  };
}

class NestedPieChartConfig extends BaseChartConfig {
  final List<PieRing> rings;
  final double ringGap;
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  NestedPieChartConfig({
    required this.rings,
    this.theme = ChartTheme.light,
    this.ringGap = 8.0,
    this.padAngle = 0.02,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.nestedPie, series: const []);

  @override
  Widget buildChart() => _NestedPieWidget(config: this);

  factory NestedPieChartConfig.fromJson(Map<String, dynamic> j) {
    final rings = (j['rings'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PieRing.fromJson)
        .toList();
    return NestedPieChartConfig(
      rings: rings,
      ringGap: (j['ringGap'] as num?)?.toDouble() ?? 8.0,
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
    'type': 'nestedPie',
    ..._pieConfigJson(this),
    'rings': rings.map((ring) => ring.toJson()).toList(),
    'series': [
      for (final ring in rings) _sliceSeries(ring.slices, name: ring.name),
    ],
    'ringGap': ringGap,
    'padAngle': padAngle,
  };
}

class _NestedPieWidget extends StatefulWidget {
  final NestedPieChartConfig config;
  const _NestedPieWidget({required this.config});
  @override
  State<_NestedPieWidget> createState() => _NestedPieState();
}

class _NestedPieState extends State<_NestedPieWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  NestedPieChartConfig get cfg => widget.config;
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
            painter: _NestedPiePainter(cfg: cfg, progress: pieAnim.value),
          ),
        ),
      ),
    ],
  );
}

class _NestedPiePainter extends ChartPainterBase {
  final NestedPieChartConfig cfg;
  final double progress;
  _NestedPiePainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _NestedPiePainter o) =>
      o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.rings.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final maxR = math.min(cx, cy) * 0.9;
    final n = cfg.rings.length;
    final ringW = (maxR - cfg.ringGap * n) / n;
    if (ringW <= 0) return;

    for (int ri = 0; ri < n; ri++) {
      final ring = cfg.rings[ri];
      final innerR = ri * (ringW + cfg.ringGap) + 4;
      final outerR = innerR + ringW;
      final total = ring.slices.fold(0.0, (a, s) => a + s.value);
      if (total == 0) continue;

      // Each ring uses a shifted palette so rings look distinct
      double start = -math.pi / 2;
      for (int si = 0; si < ring.slices.length; si++) {
        final s = ring.slices[si];
        final sweep = s.value / total * 2 * math.pi * progress;
        Color color;
        if (s.color != null) {
          try {
            color = colorCache.resolve(s.color!);
          } catch (_) {
            color = theme.palette.colorObjectAt(ri * 3 + si);
          }
        } else {
          color = theme.palette.colorObjectAt(ri * 3 + si);
        }
        final path = _wedgePath(
          center: Offset(cx, cy),
          innerR: innerR,
          outerR: outerR,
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
        canvas.drawPath(
          path,
          Paint()
            ..color = theme.backgroundColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..isAntiAlias = true,
        );
        start += sweep;
      }

      // Ring label
      final tp = textPainterCache.get(
        ring.name,
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(cx - tp.width / 2, cy - outerR - tp.height - 2));
    }
  }
}
