part of '../line_area_variants.dart';

class FunctionSeries {
  final String label;
  final String? color;
  final double Function(double x)? fn;
  const FunctionSeries({required this.label, this.color, this.fn});

  factory FunctionSeries.fromJson(Map<String, dynamic> j) => FunctionSeries(
    label: j['label']?.toString() ?? '',
    color: j['color']?.toString(),
    // JSON-driven: parse common math expressions
    fn: _parseExpr(j['label']?.toString() ?? ''),
  );

  static double Function(double)? _parseExpr(String expr) {
    final e = expr.toLowerCase().replaceAll(' ', '');
    if (e.contains('sin(2x)')) return (x) => math.sin(2 * x);
    if (e.contains('cos(2x)')) return (x) => math.cos(2 * x);
    if (e.contains('sin(x)')) return (x) => math.sin(x);
    if (e.contains('cos(x)')) return (x) => math.cos(x);
    if (e.contains('tan(x)')) return (x) => math.tan(x).clamp(-10, 10);
    if (e.contains('x^2') || e.contains('x²')) return (x) => x * x;
    if (e.contains('x^3') || e.contains('x³')) return (x) => x * x * x;
    if (e.contains('sqrt(x)') || e.contains('√x')) {
      return (x) => x >= 0 ? math.sqrt(x) : double.nan;
    }
    if (e.contains('exp(x)') || e.contains('e^x')) {
      return (x) => math.exp(x).clamp(-1e6, 1e6);
    }
    if (e.contains('abs(x)') || e.contains('|x|')) return (x) => x.abs();
    return (x) => x; // fallback: f(x) = x
  }

  Map<String, dynamic> toJson() => {
    'label': label,
    if (color != null) 'color': color,
  };
}

class FunctionPlotConfig extends BaseChartConfig {
  final List<FunctionSeries> functions;
  final double xMin, xMax, yMin, yMax;
  final int resolution;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  FunctionPlotConfig({
    required this.functions,
    this.xMin = -10,
    this.xMax = 10,
    this.yMin = -10,
    this.yMax = 10,
    this.resolution = 400,
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.functionPlot, series: const []);

  @override
  Widget buildChart() => _FuncPlotWidget(config: this);

  factory FunctionPlotConfig.fromJson(Map<String, dynamic> j) {
    final fns = (j['functions'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FunctionSeries.fromJson)
        .toList();
    return FunctionPlotConfig(
      functions: fns,
      xMin: (j['xMin'] as num?)?.toDouble() ?? -10,
      xMax: (j['xMax'] as num?)?.toDouble() ?? 10,
      yMin: (j['yMin'] as num?)?.toDouble() ?? -10,
      yMax: (j['yMax'] as num?)?.toDouble() ?? 10,
      resolution: (j['resolution'] as num?)?.toInt() ?? 400,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ..._lineVariantBaseJson(this),
    'functions': functions.map((function) => function.toJson()).toList(),
    'xMin': xMin,
    'xMax': xMax,
    'yMin': yMin,
    'yMax': yMax,
    'resolution': resolution,
    'series': [
      for (final function in functions)
        {
          'name': function.label,
          if (function.color != null) 'color': function.color,
          'data': _sampleFunction(function),
        },
    ],
  };

  List<List<Object?>> _sampleFunction(FunctionSeries function) {
    final fn = function.fn;
    if (fn == null) return const [];
    final sampleCount = resolution < 1 ? 1 : resolution + 1;
    final step = resolution <= 0 ? 0 : (xMax - xMin) / resolution;
    return [
      for (var i = 0; i < sampleCount; i++)
        _functionPointJson(xMin + (i * step), fn),
    ];
  }

  List<Object?> _functionPointJson(
    double x,
    double Function(double x) function,
  ) {
    final y = function(x);
    return [x, y.isFinite ? y : null];
  }
}

class _FuncPlotWidget extends StatefulWidget {
  final FunctionPlotConfig config;
  const _FuncPlotWidget({required this.config});
  @override
  State<_FuncPlotWidget> createState() => _FuncPlotState();
}

class _FuncPlotState extends State<_FuncPlotWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  FunctionPlotConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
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
            painter: _FuncPlotPainter(cfg: cfg, progress: _anim.value),
          ),
        ),
      ),
    ],
  );
}

class _FuncPlotPainter extends ChartPainterBase {
  final FunctionPlotConfig cfg;
  final double progress;
  _FuncPlotPainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _FuncPlotPainter o) =>
      o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final vp = ChartViewport(
      left: padL,
      top: padT,
      right: padL + plotW,
      bottom: padT + plotH,
      dataMinX: cfg.xMin,
      dataMaxX: cfg.xMax,
      dataMinY: cfg.yMin,
      dataMaxY: cfg.yMax,
    );

    // Grid
    final yTicks = ChartDataProcessor.niceYTicks(cfg.yMin, cfg.yMax);
    _drawYGrid(canvas, vp, yTicks, this, (t) => t.toStringAsFixed(0));

    // X axis ticks
    final xTicks = ChartDataProcessor.niceYTicks(cfg.xMin, cfg.xMax);
    for (final t in xTicks) {
      final x = vp.toCanvasX(t);
      canvas.drawLine(
        Offset(x, padT),
        Offset(x, padT + plotH),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        t.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, padT + plotH + 4));
    }

    // Zero lines
    final zeroY = vp.toCanvasY(0);
    if (zeroY >= padT && zeroY <= padT + plotH) {
      canvas.drawLine(
        Offset(padL, zeroY),
        Offset(padL + plotW, zeroY),
        paintCache.stroke(theme.axisColor.withValues(alpha: 0.4), 1.0),
      );
    }
    final zeroX = vp.toCanvasX(0);
    if (zeroX >= padL && zeroX <= padL + plotW) {
      canvas.drawLine(
        Offset(zeroX, padT),
        Offset(zeroX, padT + plotH),
        paintCache.stroke(theme.axisColor.withValues(alpha: 0.4), 1.0),
      );
    }

    // Each function
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padL, padT, plotW, plotH));
    final step = (cfg.xMax - cfg.xMin) / cfg.resolution;

    for (int fi = 0; fi < cfg.functions.length; fi++) {
      final fn = cfg.functions[fi];
      if (fn.fn == null) continue;
      final color = theme.seriesColor(fi, explicitColor: fn.color);
      final countVisible = (cfg.resolution * progress).toInt().clamp(
        1,
        cfg.resolution,
      );

      final path = Path();
      bool moved = false;
      for (int ri = 0; ri <= countVisible; ri++) {
        final x = cfg.xMin + ri * step;
        final y = fn.fn!(x);
        if (y.isNaN || y.isInfinite || y < cfg.yMin || y > cfg.yMax) {
          moved = false;
          continue;
        }
        final cx = vp.toCanvasX(x);
        final cy = vp.toCanvasY(y);
        if (!moved) {
          path.moveTo(cx, cy);
          moved = true;
        } else {
          path.lineTo(cx, cy);
        }
      }
      canvas.drawPath(path, paintCache.stroke(color, 2.0)..isAntiAlias = true);
    }
    canvas.restore();

    // Legend
    for (int fi = 0; fi < cfg.functions.length; fi++) {
      final fn = cfg.functions[fi];
      final color = theme.seriesColor(fi, explicitColor: fn.color);
      final tp = textPainterCache.get(
        fn.label,
        theme.typography.axisLabelStyle.copyWith(
          color: color,
          fontSize: 9.5,
          fontWeight: TenunFontWeight.w600,
        ),
      );
      tp.paint(
        canvas,
        Offset(padL + fi * (plotW / cfg.functions.length) + 4, padT + 4),
      );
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
// 7. SPARKLINE MATRIX
// ═══════════════════════════════════════════════════════════════════════════
