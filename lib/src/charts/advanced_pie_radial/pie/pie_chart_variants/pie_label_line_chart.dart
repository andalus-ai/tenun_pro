part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 8. PIE WITH LABEL-LINE ADJUST
// ═══════════════════════════════════════════════════════════════════════════
/// Pie chart with leader lines from slices to external labels.
/// The label-line length and angle offset are configurable per-slice.
class PieLabelLineConfig extends BaseChartConfig {
  final List<PieSlice> slices;
  final double labelLineLength;
  final double labelLineAngleOffset; // extra rotation applied to leader line
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  PieLabelLineConfig({
    required this.slices,
    this.theme = ChartTheme.light,
    this.labelLineLength = 28.0,
    this.labelLineAngleOffset = 0.0,
    this.padAngle = 0.02,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.pie, series: const []);

  @override
  Widget buildChart() => _PieLabelLineWidget(config: this);

  factory PieLabelLineConfig.fromJson(Map<String, dynamic> j) {
    final slices =
        (j['slices'] as List? ??
                (j['series'] as List? ?? [])
                    .expand((s) => (s is Map ? s['data'] as List? ?? [] : []))
                    .toList())
            .whereType<Map<String, dynamic>>()
            .map(PieSlice.fromJson)
            .toList();
    return PieLabelLineConfig(
      slices: slices,
      labelLineLength: (j['labelLineLength'] as num?)?.toDouble() ?? 28.0,
      labelLineAngleOffset:
          (j['labelLineAngleOffset'] as num?)?.toDouble() ?? 0.0,
      padAngle: (j['padAngle'] as num?)?.toDouble() ?? 0.02,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'pieLabelLine',
    ..._pieConfigJson(this),
    'series': [_sliceSeries(slices)],
    'labelLineLength': labelLineLength,
    'labelLineAngleOffset': labelLineAngleOffset,
    'padAngle': padAngle,
  };
}

class _PieLabelLineWidget extends StatefulWidget {
  final PieLabelLineConfig config;
  const _PieLabelLineWidget({required this.config});
  @override
  State<_PieLabelLineWidget> createState() => _PieLLState();
}

class _PieLLState extends State<_PieLabelLineWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  PieLabelLineConfig get cfg => widget.config;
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
            painter: _PieLLPainter(cfg: cfg, progress: pieAnim.value),
          ),
        ),
      ),
    ],
  );
}

class _PieLLPainter extends ChartPainterBase {
  final PieLabelLineConfig cfg;
  final double progress;
  _PieLLPainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _PieLLPainter o) => o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.slices.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    // Shrink pie to leave room for labels
    final r = math.min(cx, cy) * 0.58;
    final total = cfg.slices.fold(0.0, (a, s) => a + s.value);
    if (total == 0) return;

    double start = -math.pi / 2;
    for (int i = 0; i < cfg.slices.length; i++) {
      final s = cfg.slices[i];
      final sweep = s.value / total * 2 * math.pi * progress;
      final color = _sliceColor(s, i, theme);
      final midAngle = start + sweep / 2 + cfg.labelLineAngleOffset;

      // Slice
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

      // Leader line + label
      if (sweep > 0.05) {
        final p1 = Offset(
          cx + r * math.cos(midAngle),
          cy + r * math.sin(midAngle),
        );
        final p2 = Offset(
          cx + (r + cfg.labelLineLength) * math.cos(midAngle),
          cy + (r + cfg.labelLineLength) * math.sin(midAngle),
        );
        // Short elbow
        final elbowX = midAngle > 0 && midAngle < math.pi
            ? p2.dx + 12
            : p2.dx - 12;
        final p3 = Offset(elbowX, p2.dy);

        canvas.drawLine(
          p1,
          p2,
          paintCache.stroke(color, 1.2)..isAntiAlias = true,
        );
        canvas.drawLine(
          p2,
          p3,
          paintCache.stroke(color, 1.2)..isAntiAlias = true,
        );
        canvas.drawCircle(
          p1,
          2,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill,
        );

        final pct = '${(s.value / total * 100).toStringAsFixed(0)}%';
        final lblStr = '${s.name}\n$pct';
        final align = elbowX > cx ? TextAlign.left : TextAlign.right;
        final tp = textPainterCache.get(
          lblStr,
          theme.typography.axisLabelStyle.copyWith(
            color: theme.titleColor,
            fontSize: 9,
          ),
          align: align,
          maxWidth: 80,
        );
        final lx = align == TextAlign.left ? p3.dx + 3 : p3.dx - tp.width - 3;
        tp.paint(canvas, Offset(lx, p3.dy - tp.height / 2));
      }
      start += sweep;
    }
  }
}
