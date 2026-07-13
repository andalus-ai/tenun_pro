part of '../line_area_variants.dart';

class LogAxisChartConfig extends BaseChartConfig {
  final List<String> categories;
  final double logBase;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  LogAxisChartConfig({
    this.categories = const [],
    required super.series,
    this.theme = ChartTheme.light,
    this.logBase = 10,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.logAxis);

  @override
  Widget buildChart() => _LogAxisWidget(config: this);

  factory LogAxisChartConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (j['series'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Series.fromJson)
        .toList();
    return LogAxisChartConfig(
      categories: cats,
      series: s,
      logBase: (j['logBase'] as num?)?.toDouble() ?? 10,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ..._lineVariantBaseJson(this),
    'categories': categories,
    'logBase': logBase,
  };
}

class _LogAxisWidget extends StatefulWidget {
  final LogAxisChartConfig config;
  const _LogAxisWidget({required this.config});
  @override
  State<_LogAxisWidget> createState() => _LogAxisState();
}

class _LogAxisState extends State<_LogAxisWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  LogAxisChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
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
            painter: _LogAxisPainter(cfg: cfg, progress: _anim.value),
          ),
        ),
      ),
    ],
  );
}

class _LogAxisPainter extends ChartPainterBase {
  final LogAxisChartConfig cfg;
  final double progress;
  _LogAxisPainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _LogAxisPainter o) =>
      o.progress != progress;

  double _log(double v) => v <= 0 ? 0 : math.log(v) / math.log(cfg.logBase);

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.series.isEmpty) return;
    const padL = 58.0, padR = 12.0, padT = 16.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    final allVals = cfg.series
        .expand((s) => (s.data ?? []).map((v) => (v as num).toDouble()))
        .where((v) => v > 0)
        .toList();
    if (allVals.isEmpty) return;
    final logMin = _log(allVals.reduce(math.min) * 0.8);
    final logMax = _log(allVals.reduce(math.max) * 1.2);

    // Log ticks at powers of logBase
    final minPow = logMin.floor(), maxPow = logMax.ceil();
    final ticks = List.generate(
      maxPow - minPow + 1,
      (i) => math.pow(cfg.logBase, minPow + i).toDouble(),
    );

    for (final t in ticks) {
      final ly = _log(t);
      final y = padT + plotH * (1 - (ly - logMin) / (logMax - logMin));
      if (y < padT || y > padT + plotH) continue;
      canvas.drawLine(
        Offset(padL, y),
        Offset(padL + plotW, y),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final lbl = t >= 1e9
          ? '${(t / 1e9).toStringAsFixed(0)}B'
          : t >= 1e6
          ? '${(t / 1e6).toStringAsFixed(0)}M'
          : t >= 1e3
          ? '${(t / 1e3).toStringAsFixed(0)}K'
          : t.toStringAsFixed(0);
      final tp = textPainterCache.get(
        lbl,
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 8.5,
        ),
        align: TextAlign.right,
        maxWidth: 52,
      );
      tp.paint(canvas, Offset(padL - tp.width - 4, y - tp.height / 2));
    }

    for (int si = 0; si < cfg.series.length; si++) {
      final s = cfg.series[si];
      final vals = (s.data ?? []).map((v) => (v as num).toDouble()).toList();
      final n = vals.length;
      final color = theme.seriesColor(si, explicitColor: s.color);

      final pts = <Offset>[];
      for (int i = 0; i < n; i++) {
        if (vals[i] <= 0) continue;
        final logY = _log(vals[i]);
        final animLogY = logMin + (logY - logMin) * progress;
        final y = padT + plotH * (1 - (animLogY - logMin) / (logMax - logMin));
        pts.add(Offset(padL + i / (n - 1) * plotW, y));
      }
      canvas.drawPath(
        _smoothPath(pts),
        paintCache.stroke(color, 2.2)..isAntiAlias = true,
      );
    }

    // X labels
    final n = cfg.series.first.data?.length ?? 0;
    for (int i = 0; i < n; i++) {
      if (cfg.categories.isNotEmpty &&
          i < cfg.categories.length &&
          (i % math.max(1, (n / 8).round()) == 0 || i == n - 1)) {
        final tp = textPainterCache.get(
          cfg.categories[i],
          theme.typography.axisLabelStyle.copyWith(
            color: theme.axisLabelColor,
            fontSize: 9,
          ),
        );
        tp.paint(
          canvas,
          Offset(padL + i / (n - 1) * plotW - tp.width / 2, padT + plotH + 4),
        );
      }
    }
    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(Offset(padL, padT), Offset(padL, padT + plotH), axisPaint);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 6. FUNCTION PLOT  (y = f(x))
// ═══════════════════════════════════════════════════════════════════════════
/// Plot mathematical expressions. [expressions] is a list of Dart function
/// strings evaluated at runtime — or supply [functions] directly for type safety.
///
/// JSON:
/// ```json
/// { "type": "functionPlot",
///   "xMin": -6.28, "xMax": 6.28, "yMin": -1.2, "yMax": 1.2,
///   "functions": [
///     {"label": "sin(x)",  "color": "#42A5F5"},
///     {"label": "cos(x)",  "color": "#EF5350"},
///     {"label": "sin(2x)", "color": "#66BB6A"}
///   ]}
/// ```
/// (Provide [functions] callbacks programmatically for full power.)
