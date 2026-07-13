part of '../line_area_variants.dart';

class ConfidenceBandPoint {
  final double x, y, lower, upper;
  const ConfidenceBandPoint({
    required this.x,
    required this.y,
    required this.lower,
    required this.upper,
  });
  factory ConfidenceBandPoint.fromJson(Map<String, dynamic> j) =>
      ConfidenceBandPoint(
        x: _readDouble(j['x']),
        y: _readDouble(j['y']),
        lower: _readDouble(j['lower'], _readDouble(j['y']) - 10),
        upper: _readDouble(j['upper'], _readDouble(j['y']) + 10),
      );

  Map<String, dynamic> toJson() => {
    'x': x,
    'y': y,
    'lower': lower,
    'upper': upper,
  };
}

class LineConfidenceBandConfig extends BaseChartConfig {
  final List<ConfidenceBandPoint> points;
  final String? bandColor;
  final double bandOpacity;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  LineConfidenceBandConfig({
    required this.points,
    this.theme = ChartTheme.light,
    this.bandColor,
    this.bandOpacity = 0.22,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.lineConfidenceBand, series: const []);

  @override
  Widget buildChart() => _ConfBandWidget(config: this);

  factory LineConfidenceBandConfig.fromJson(Map<String, dynamic> j) {
    final pts = (j['points'] as List? ?? [])
        .whereType<Map>()
        .map(
          (point) =>
              ConfidenceBandPoint.fromJson(Map<String, dynamic>.from(point)),
        )
        .toList();
    return LineConfidenceBandConfig(
      points: pts,
      bandColor: j['bandColor']?.toString(),
      bandOpacity: (j['bandOpacity'] as num?)?.toDouble() ?? 0.22,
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
    'points': points.map((point) => point.toJson()).toList(),
    if (bandColor != null) 'bandColor': bandColor,
    'bandOpacity': bandOpacity,
  };
}

class _ConfBandWidget extends StatefulWidget {
  final LineConfidenceBandConfig config;
  const _ConfBandWidget({required this.config});
  @override
  State<_ConfBandWidget> createState() => _ConfBandState();
}

class _ConfBandState extends State<_ConfBandWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  LineConfidenceBandConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_ConfBandWidget oldWidget) {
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
            painter: _ConfBandPainter(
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

class _ConfBandPainter extends ChartPainterBase {
  final LineConfidenceBandConfig cfg;
  final double progress;
  final String dataSignature;
  _ConfBandPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _ConfBandPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.points.isEmpty) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 24.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    final pts = cfg.points;
    final xMin = pts.map((p) => p.x).reduce(math.min);
    final xMax = pts.map((p) => p.x).reduce(math.max);
    final allY = pts.expand((p) => [p.lower, p.upper]);
    double yMin = allY.reduce(math.min), yMax = allY.reduce(math.max);
    final yPad = (yMax - yMin) * 0.1;
    yMin -= yPad;
    yMax += yPad;

    final vp = ChartViewport(
      left: padL,
      top: padT,
      right: padL + plotW,
      bottom: padT + plotH,
      dataMinX: xMin,
      dataMaxX: xMax,
      dataMinY: yMin,
      dataMaxY: yMax,
    );

    final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
    _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(1));

    final mainColor = theme.seriesColor(0);
    Color bandC;
    try {
      bandC = cfg.bandColor != null
          ? colorCache.resolve(cfg.bandColor!)
          : mainColor;
    } catch (_) {
      bandC = mainColor;
    }

    // Interpolate bounds toward y (animate from centre)
    Offset toUpper(int i) {
      final p = pts[i];
      return Offset(
        vp.toCanvasX(p.x),
        vp.toCanvasY(p.y + (p.upper - p.y) * progress),
      );
    }

    Offset toLower(int i) {
      final p = pts[i];
      return Offset(
        vp.toCanvasX(p.x),
        vp.toCanvasY(p.y - (p.y - p.lower) * progress),
      );
    }

    Offset toMid(int i) =>
        Offset(vp.toCanvasX(pts[i].x), vp.toCanvasY(pts[i].y));

    final upperPts = List.generate(pts.length, toUpper);
    final lowerPts = List.generate(pts.length, toLower);
    final midPts = List.generate(pts.length, toMid);

    // Band fill
    final bandPath = _smoothPath(upperPts);
    for (int i = lowerPts.length - 1; i >= 0; i--) {
      if (i == lowerPts.length - 1) {
        bandPath.lineTo(lowerPts[i].dx, lowerPts[i].dy);
      } else {
        final p0 = lowerPts[i + 1], p1 = lowerPts[i];
        final cp = (p1.dx - p0.dx) * 0.4;
        bandPath.cubicTo(p0.dx - cp, p0.dy, p1.dx + cp, p1.dy, p1.dx, p1.dy);
      }
    }
    bandPath.close();
    canvas.drawPath(
      bandPath,
      Paint()
        ..color = bandC.withValues(alpha: cfg.bandOpacity)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Upper / lower dashed borders
    canvas.drawPath(
      _smoothPath(upperPts),
      paintCache.stroke(bandC.withValues(alpha: 0.5), 1.0)..isAntiAlias = true,
    );
    canvas.drawPath(
      _smoothPath(lowerPts),
      paintCache.stroke(bandC.withValues(alpha: 0.5), 1.0)..isAntiAlias = true,
    );

    // Main line
    canvas.drawPath(
      _smoothPath(midPts),
      paintCache.stroke(mainColor, 2.2)..isAntiAlias = true,
    );

    // Dots
    for (final p in midPts) {
      canvas.drawCircle(
        p,
        3.5,
        Paint()
          ..color = mainColor
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawCircle(
        p,
        3.5,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..isAntiAlias = true,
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
// 4. LINE WITH MARK-LINES
// ═══════════════════════════════════════════════════════════════════════════
