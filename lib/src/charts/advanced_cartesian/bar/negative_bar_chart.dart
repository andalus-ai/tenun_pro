part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 7. HORIZONTAL BAR WITH NEGATIVE VALUES
// ═══════════════════════════════════════════════════════════════════════════
/// Horizontal diverging bar chart — bars extend left for negative,
/// right for positive values with a shared zero baseline.
///
/// JSON:
/// ```json
/// { "type": "negativeBar",
///   "categories": ["Profit","Revenue","Costs","Growth"],
///   "series": [
///     {"name":"2024","data":[120,-80,200,-30]}
///   ]}
/// ```
class NegativeBarConfig extends BaseChartConfig {
  final List<String> categories;
  final bool showValues;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  NegativeBarConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.showValues = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.negativeBar);

  @override
  Widget buildChart() => _NegativeBarWidget(config: this);

  factory NegativeBarConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return NegativeBarConfig(
      categories: cats,
      series: s,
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
    'showValues': showValues,
  };
}

class _NegativeBarWidget extends StatefulWidget {
  final NegativeBarConfig config;
  const _NegativeBarWidget({required this.config});
  @override
  State<_NegativeBarWidget> createState() => _NegBarState();
}

class _NegBarState extends State<_NegativeBarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  NegativeBarConfig get cfg => widget.config;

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
  void didUpdateWidget(covariant _NegativeBarWidget oldWidget) {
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
            painter: _NegBarPainter(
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

class _NegBarPainter extends ChartPainterBase {
  final NegativeBarConfig cfg;
  final double progress;
  final String dataSignature;
  _NegBarPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _NegBarPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    const padL = 90.0, padR = 24.0, padT = 16.0, padB = 24.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final rowH = plotH / n;
    final barH = rowH * 0.55;

    // X range
    double minVal = 0, maxVal = 0;
    for (final s in cfg.series) {
      for (final v in s.data ?? []) {
        final d = (v as num).toDouble();
        if (d < minVal) {
          minVal = d;
        }
        if (d > maxVal) {
          maxVal = d;
        }
      }
    }
    final absMax = math.max(minVal.abs(), maxVal.abs()) * 1.15;
    if (absMax == 0) return;

    // Zero line X
    final zeroX =
        padL +
        plotW *
            (minVal.abs() / (minVal.abs() + maxVal.abs())).clamp(0.05, 0.95);

    double toX(double v) => zeroX + (v / absMax) * (plotW * 0.5) * progress;

    // Grid lines
    final ticks = ChartDataProcessor.niceYTicks(minVal, maxVal);
    for (final t in ticks) {
      final x = toX(t);
      if (x < padL || x > padL + plotW) continue;
      canvas.drawLine(
        Offset(x, padT),
        Offset(x, padT + plotH),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        t.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 8.5,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, padT + plotH + 3));
    }

    // Zero line
    canvas.drawLine(
      Offset(zeroX, padT - 4),
      Offset(zeroX, padT + plotH),
      paintCache.stroke(theme.axisColor, 1.2),
    );

    final ns = cfg.series.length;
    for (int ci = 0; ci < n; ci++) {
      final cy = padT + (ci + 0.5) * rowH;

      // Label
      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
        maxWidth: padL - 8,
        align: TextAlign.right,
      );
      lbl.paint(canvas, Offset(padL - lbl.width - 6, cy - lbl.height / 2));

      for (int si = 0; si < ns; si++) {
        final s = cfg.series[si];
        if (s.data == null || ci >= s.data!.length) continue;
        final val = (s.data![ci] as num).toDouble();
        final isNeg = val < 0;
        final color = isNeg
            ? const Color(0xFFEF5350)
            : theme.seriesColor(si, explicitColor: s.color);

        final bH = barH / ns;
        final bY = cy - barH / 2 + si * bH;
        final x1 = toX(val);
        final left = isNeg ? x1 : zeroX;
        final right = isNeg ? zeroX : x1;

        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(left, bY, (right - left).abs(), bH - 2),
            topRight: Radius.circular(isNeg ? 0 : 3),
            bottomRight: Radius.circular(isNeg ? 0 : 3),
            topLeft: Radius.circular(isNeg ? 3 : 0),
            bottomLeft: Radius.circular(isNeg ? 3 : 0),
          ),
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

        if (cfg.showValues) {
          final vtp = textPainterCache.get(
            val.toStringAsFixed(0),
            (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
                .copyWith(
                  color: color,
                  fontSize: 9,
                  fontWeight: TenunFontWeight.w600,
                ),
          );
          final vx = isNeg ? x1 - vtp.width - 4 : x1 + 4;
          vtp.paint(canvas, Offset(vx, bY + (bH - vtp.height) / 2));
        }
      }
    }

    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
  }
}
