part of '../line_area_variants.dart';

class LineGradientChartConfig extends BaseChartConfig {
  final List<String> categories;
  final String gradientStart, gradientEnd;
  final bool fillArea;
  final double fillOpacity;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  LineGradientChartConfig({
    this.categories = const [],
    required super.series,
    this.theme = ChartTheme.light,
    this.gradientStart = '#42A5F5',
    this.gradientEnd = '#26C6DA',
    this.fillArea = true,
    this.fillOpacity = 0.25,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.lineGradient);

  @override
  Widget buildChart() => _LineGradientWidget(config: this);

  factory LineGradientChartConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (j['series'] as List? ?? [])
        .whereType<Map>()
        .map((series) => Series.fromJson(Map<String, dynamic>.from(series)))
        .toList();
    return LineGradientChartConfig(
      categories: cats,
      series: s,
      gradientStart: j['gradientStart']?.toString() ?? '#42A5F5',
      gradientEnd: j['gradientEnd']?.toString() ?? '#26C6DA',
      fillArea: j['fillArea'] as bool? ?? true,
      fillOpacity: (j['fillOpacity'] as num?)?.toDouble() ?? 0.25,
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
    'gradientStart': gradientStart,
    'gradientEnd': gradientEnd,
    'fillArea': fillArea,
    'fillOpacity': fillOpacity,
  };
}

class _LineGradientWidget extends StatefulWidget {
  final LineGradientChartConfig config;
  const _LineGradientWidget({required this.config});
  @override
  State<_LineGradientWidget> createState() => _LineGradState();
}

class _LineGradState extends State<_LineGradientWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  LineGradientChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_LineGradientWidget oldWidget) {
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
            painter: _LineGradPainter(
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

class _LineGradPainter extends ChartPainterBase {
  final LineGradientChartConfig cfg;
  final double progress;
  final String dataSignature;
  _LineGradPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _LineGradPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.series.isEmpty) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    Color cStart, cEnd;
    try {
      cStart = colorCache.resolve(cfg.gradientStart);
    } catch (_) {
      cStart = Colors.blue.shade300;
    }
    try {
      cEnd = colorCache.resolve(cfg.gradientEnd);
    } catch (_) {
      cEnd = Colors.cyan.shade300;
    }

    for (int si = 0; si < cfg.series.length; si++) {
      final s = cfg.series[si];
      final vals = (s.data ?? []).map((v) => (v as num).toDouble()).toList();
      if (vals.isEmpty) continue;
      final n = vals.length;

      double yMin = vals.reduce(math.min), yMax = vals.reduce(math.max);
      final yPad = (yMax - yMin) * 0.1 + 1;
      yMin -= yPad;
      yMax += yPad;
      final vp = ChartViewport(
        left: padL,
        top: padT,
        right: padL + plotW,
        bottom: padT + plotH,
        dataMinX: 0,
        dataMaxX: (n - 1).toDouble(),
        dataMinY: yMin,
        dataMaxY: yMax,
      );

      if (si == 0) {
        final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
        _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(0));
      }

      final pts = List.generate(n, (i) {
        final animVal = yMin + (vals[i] - yMin) * progress;
        return Offset(vp.toCanvasX(i.toDouble()), vp.toCanvasY(animVal));
      });

      final linePath = _smoothPath(pts);
      final plotRect = Rect.fromLTWH(padL, padT, plotW, plotH);

      // Gradient stroke
      final gradShader = LinearGradient(
        colors: [cStart, cEnd],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(plotRect);
      canvas.drawPath(
        linePath,
        Paint()
          ..shader = gradShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..isAntiAlias = true
          ..strokeCap = StrokeCap.round,
      );

      // Gradient fill
      if (cfg.fillArea) {
        final areaPath = Path.from(linePath)
          ..lineTo(pts.last.dx, padT + plotH)
          ..lineTo(pts.first.dx, padT + plotH)
          ..close();
        final fillShader = LinearGradient(
          colors: [
            cStart.withValues(alpha: cfg.fillOpacity),
            cEnd.withValues(alpha: 0.05),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(plotRect);
        canvas.drawPath(
          areaPath,
          Paint()
            ..shader = fillShader
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }

      // X labels
      for (int i = 0; i < n; i++) {
        if (cfg.categories.isNotEmpty && i < cfg.categories.length) {
          final tp = textPainterCache.get(
            cfg.categories[i],
            theme.typography.axisLabelStyle.copyWith(
              color: theme.axisLabelColor,
              fontSize: 9,
            ),
          );
          if (i % math.max(1, (n / 8).round()) == 0 || i == n - 1) {
            tp.paint(
              canvas,
              Offset(pts[i].dx - tp.width / 2, padT + plotH + 4),
            );
          }
        }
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
// 3. LINE WITH CONFIDENCE BAND
// ═══════════════════════════════════════════════════════════════════════════
