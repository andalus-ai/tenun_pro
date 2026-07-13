part of '../line_area_variants.dart';

class IntradayPoint {
  final double x; // time as numeric (e.g. seconds since midnight)
  final double? y; // null = break (no-data gap)
  const IntradayPoint({required this.x, this.y});
  factory IntradayPoint.fromJson(Map<String, dynamic> j) => IntradayPoint(
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toJson() => {'x': x, if (y != null) 'y': y};
}

class IntradayLineConfig extends BaseChartConfig {
  final List<IntradayPoint> points;
  final String xLabel, yLabel;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  IntradayLineConfig({
    required this.points,
    this.xLabel = 'Time',
    this.yLabel = 'Price',
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.intradayLine, series: const []);

  @override
  Widget buildChart() => _IntradayWidget(config: this);

  factory IntradayLineConfig.fromJson(Map<String, dynamic> j) {
    final pts = (j['points'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(IntradayPoint.fromJson)
        .toList();
    return IntradayLineConfig(
      points: pts,
      xLabel: j['xLabel']?.toString() ?? 'Time',
      yLabel: j['yLabel']?.toString() ?? 'Price',
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ..._lineVariantBaseJson(this),
    'points': points.map((point) => point.toJson()).toList(),
    'series': [
      {
        'data': [
          for (final point in points) [point.x, point.y],
        ],
      },
    ],
    'xLabel': xLabel,
    'yLabel': yLabel,
  };
}

class _IntradayWidget extends StatefulWidget {
  final IntradayLineConfig config;
  const _IntradayWidget({required this.config});
  @override
  State<_IntradayWidget> createState() => _IntradayState();
}

class _IntradayState extends State<_IntradayWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  IntradayLineConfig get cfg => widget.config;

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
            painter: _IntradayPainter(cfg: cfg, progress: _anim.value),
          ),
        ),
      ),
    ],
  );
}

class _IntradayPainter extends ChartPainterBase {
  final IntradayLineConfig cfg;
  final double progress;
  _IntradayPainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _IntradayPainter o) =>
      o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = cfg.points.where((p) => p.y != null).toList();
    if (pts.isEmpty) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 24.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    final xMin = cfg.points.map((p) => p.x).reduce(math.min);
    final xMax = cfg.points.map((p) => p.x).reduce(math.max);
    final yVals = pts.map((p) => p.y!);
    double yMin = yVals.reduce(math.min), yMax = yVals.reduce(math.max);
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

    // Count visible points based on progress
    final allPts = cfg.points;
    final visible = (allPts.length * progress).round().clamp(0, allPts.length);
    final color = theme.seriesColor(0);

    // Draw segments, breaking at null y
    final path = Path();
    bool drawing = false;
    for (int i = 0; i < visible; i++) {
      final p = allPts[i];
      if (p.y == null) {
        drawing = false;
        continue;
      }
      final cx = vp.toCanvasX(p.x);
      final cy = vp.toCanvasY(p.y!);
      if (!drawing) {
        path.moveTo(cx, cy);
        drawing = true;
      } else {
        path.lineTo(cx, cy);
      }
    }
    canvas.drawPath(path, paintCache.stroke(color, 1.8)..isAntiAlias = true);

    // Break indicators
    for (int i = 1; i < visible; i++) {
      if (allPts[i].y == null && allPts[i - 1].y != null) {
        final cx = vp.toCanvasX(allPts[i].x);
        canvas.drawLine(
          Offset(cx, padT),
          Offset(cx, padT + plotH),
          paintCache.stroke(theme.gridColor.withValues(alpha: 0.5), 1.0)
            ..strokeWidth = 1.0,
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
// 9. LINE CLICK TO ADD POINTS
// ═══════════════════════════════════════════════════════════════════════════
