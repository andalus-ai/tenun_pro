part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 4. BAR WITH LABEL ROTATION
// ═══════════════════════════════════════════════════════════════════════════
/// Standard bar chart where X-axis category labels are rendered at a
/// configurable rotation angle (default 45°). Useful for long labels.
///
/// JSON:
/// ```json
/// { "type": "barLabelRotation", "labelRotation": 45,
///   "categories": ["January","February","March","April"],
///   "series": [{ "name": "Revenue", "data": [820,932,901,934] }] }
/// ```
class BarLabelRotationConfig extends BaseChartConfig {
  final List<String> categories;
  final double labelRotation; // degrees, 0–90
  final double barWidthRatio;
  final bool showValues;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarLabelRotationConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.labelRotation = 45.0,
    this.barWidthRatio = 0.55,
    this.showValues = false,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barLabelRotation);

  @override
  Widget buildChart() => BarLabelRotationWidget(config: this);

  factory BarLabelRotationConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarLabelRotationConfig(
      categories: cats,
      series: s,
      labelRotation: _readDouble(j['labelRotation'], 45.0),
      barWidthRatio: _readDouble(j['barWidthRatio'], 0.55),
      showValues: j['showValues'] as bool? ?? false,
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
    'labelRotation': labelRotation,
    'barWidthRatio': barWidthRatio,
    'showValues': showValues,
  };
}

class BarLabelRotationWidget extends StatefulWidget {
  final BarLabelRotationConfig config;
  const BarLabelRotationWidget({super.key, required this.config});
  @override
  State<BarLabelRotationWidget> createState() => _BarLabelRotState();
}

class _BarLabelRotState extends State<BarLabelRotationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  BarLabelRotationConfig get cfg => widget.config;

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
  void didUpdateWidget(BarLabelRotationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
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
            painter: _BarRotLblPainter(
              cfg: cfg,
              progress: _anim.value,
              dataSignature: _dataSignature,
            ),
          ),
        ),
      ),
    ],
  );
}

class _BarRotLblPainter extends ChartPainterBase {
  final BarLabelRotationConfig cfg;
  final double progress;
  final String dataSignature;
  _BarRotLblPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarRotLblPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    final angle = cfg.labelRotation * math.pi / 180;
    // Estimate bottom padding from rotated label height
    final approxLabelH = (10.0 * math.sin(angle) * 8 + 20).clamp(24.0, 80.0);
    const padL = 48.0, padR = 12.0, padT = 24.0;
    final padB = approxLabelH + 6;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final slotW = plotW / n;
    final barW = slotW * cfg.barWidthRatio;

    double maxVal = 0;
    for (final s in cfg.series) {
      for (final v in s.data ?? []) {
        final d = (v as num).toDouble();
        if (d > maxVal) {
          maxVal = d;
        }
      }
    }
    if (maxVal == 0) return;
    maxVal *= 1.1;

    double toY(double v) => padT + plotH * (1 - v / maxVal * progress);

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
    for (int ci = 0; ci < n; ci++) {
      final cx = padL + (ci + 0.5) * slotW;

      for (int si = 0; si < nseries; si++) {
        final s = cfg.series[si];
        final d = s.data;
        if (d == null || ci >= d.length) continue;
        final color = theme.seriesColor(si, explicitColor: s.color);
        final val = (d[ci] as num).toDouble();
        final groupBarW = barW / nseries;
        final barX = cx - barW / 2 + si * groupBarW;
        final y = toY(val);
        _drawRoundedTopRect(
          canvas,
          Rect.fromLTWH(barX, y, groupBarW - 2, padT + plotH - y),
          3,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }

      // Rotated label
      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      canvas.save();
      canvas.translate(cx, padT + plotH + 4);
      canvas.rotate(angle);
      lbl.paint(canvas, Offset(0, 0));
      canvas.restore();
    }

    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(Offset(padL, padT), Offset(padL, padT + plotH), axisPaint);
  }
}
