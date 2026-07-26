part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 6. PARTITION PIE  (one slice subdivided)
// ═══════════════════════════════════════════════════════════════════════════
class PartitionPieChartConfig extends BaseChartConfig {
  final List<PieSlice> mainSlices;
  final int partitionIndex;
  final List<PieSlice> subSlices;
  final double padAngle;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  PartitionPieChartConfig({
    required this.mainSlices,
    required this.partitionIndex,
    required this.subSlices,
    this.theme = ChartTheme.light,
    this.padAngle = 0.02,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.partitionPie, series: const []);

  @override
  Widget buildChart() => _PartitionPieWidget(config: this);

  factory PartitionPieChartConfig.fromJson(Map<String, dynamic> j) {
    final main = (j['mainSlices'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PieSlice.fromJson)
        .toList();
    final sub = (j['subSlices'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PieSlice.fromJson)
        .toList();
    return PartitionPieChartConfig(
      mainSlices: main,
      partitionIndex: (j['partitionIndex'] as num?)?.toInt() ?? 0,
      subSlices: sub,
      padAngle: (j['padAngle'] as num?)?.toDouble() ?? 0.02,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'partitionPie',
    ..._pieConfigJson(this),
    'mainSlices': mainSlices.map((slice) => slice.toJson()).toList(),
    'partitionIndex': partitionIndex,
    'subSlices': subSlices.map((slice) => slice.toJson()).toList(),
    'series': [
      _sliceSeries(mainSlices, name: 'main'),
      _sliceSeries(subSlices, name: 'partition'),
    ],
    'padAngle': padAngle,
  };
}

class _PartitionPieWidget extends StatefulWidget {
  final PartitionPieChartConfig config;
  const _PartitionPieWidget({required this.config});
  @override
  State<_PartitionPieWidget> createState() => _PartPieState();
}

class _PartPieState extends State<_PartitionPieWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  PartitionPieChartConfig get cfg => widget.config;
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
            painter: _PartPiePainter(cfg: cfg, progress: pieAnim.value),
          ),
        ),
      ),
    ],
  );
}

class _PartPiePainter extends ChartPainterBase {
  final PartitionPieChartConfig cfg;
  final double progress;
  _PartPiePainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _PartPiePainter o) =>
      o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.mainSlices.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final outerR = math.min(cx, cy) * 0.80;
    final innerR = 0.0;
    final total = cfg.mainSlices.fold(0.0, (a, s) => a + s.value);
    if (total == 0) return;

    double start = -math.pi / 2;
    for (int i = 0; i < cfg.mainSlices.length; i++) {
      final s = cfg.mainSlices[i];
      final sweep = s.value / total * 2 * math.pi * progress;
      final color = _sliceColor(s, i, theme);

      if (i == cfg.partitionIndex && cfg.subSlices.isNotEmpty) {
        // Draw sub-slices within this slice's angular range
        final subTotal = cfg.subSlices.fold(0.0, (a, ss) => a + ss.value);
        if (subTotal > 0) {
          double subStart = start + cfg.padAngle / 2;
          for (int si = 0; si < cfg.subSlices.length; si++) {
            final ss = cfg.subSlices[si];
            final subSweep = ss.value / subTotal * (sweep - cfg.padAngle);
            Color subColor;
            if (ss.color != null) {
              try {
                subColor = colorCache.resolve(ss.color!);
              } catch (_) {
                subColor = Color.lerp(color, Colors.white, 0.3 + si * 0.15)!;
              }
            } else {
              subColor = Color.lerp(color, Colors.white, 0.3 + si * 0.15)!;
            }
            final path = _wedgePath(
              center: Offset(cx, cy),
              innerR: innerR,
              outerR: outerR,
              startAngle: subStart + cfg.padAngle * 0.3,
              sweepAngle: subSweep - cfg.padAngle * 0.3,
            );
            canvas.drawPath(
              path,
              Paint()
                ..color = subColor
                ..style = PaintingStyle.fill
                ..isAntiAlias = true,
            );
            // Sub label
            if (subSweep > 0.15) {
              final mid = subStart + subSweep / 2;
              final lr = outerR * 0.65;
              final tp = textPainterCache.get(
                ss.name,
                (theme.typography.dataLabelStyle ??
                        theme.typography.axisLabelStyle)
                    .copyWith(color: Colors.white, fontSize: 8),
              );
              tp.paint(
                canvas,
                Offset(
                  cx + lr * math.cos(mid) - tp.width / 2,
                  cy + lr * math.sin(mid) - tp.height / 2,
                ),
              );
            }
            subStart += subSweep;
          }
        }
      } else {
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
        // Label
        if (sweep > 0.2) {
          final mid = start + sweep / 2;
          final tp = textPainterCache.get(
            s.name,
            (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
                .copyWith(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: TenunFontWeight.w600,
                ),
          );
          tp.paint(
            canvas,
            Offset(
              cx + outerR * 0.6 * math.cos(mid) - tp.width / 2,
              cy + outerR * 0.6 * math.sin(mid) - tp.height / 2,
            ),
          );
        }
      }
      start += sweep;
    }
  }
}
