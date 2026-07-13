part of '../line_area_variants.dart';

class LineClickAddConfig extends BaseChartConfig {
  final List<double> initialX, initialY;
  final String? seriesName;
  final void Function(double x, double y)? onPointAdded;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  LineClickAddConfig({
    this.initialX = const [],
    this.initialY = const [],
    this.seriesName,
    this.onPointAdded,
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.lineClickAdd, series: const []);

  @override
  Widget buildChart() => LineClickAddWidget(config: this);

  factory LineClickAddConfig.fromJson(Map<String, dynamic> j) =>
      LineClickAddConfig(
        initialX: (j['initialX'] as List? ?? [])
            .map<double>((v) => (v as num).toDouble())
            .toList(),
        initialY: (j['initialY'] as List? ?? [])
            .map<double>((v) => (v as num).toDouble())
            .toList(),
        seriesName: j['seriesName']?.toString(),
        title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      );
  @override
  Map<String, dynamic> toJson() {
    final count = math.min(initialX.length, initialY.length);
    return {
      ..._lineVariantBaseJson(this),
      'initialX': initialX,
      'initialY': initialY,
      if (seriesName != null) 'seriesName': seriesName,
      'series': [
        {
          if (seriesName != null) 'name': seriesName,
          'data': [
            for (var i = 0; i < count; i++) [initialX[i], initialY[i]],
          ],
        },
      ],
    };
  }
}

class LineClickAddWidget extends StatefulWidget {
  final LineClickAddConfig config;
  const LineClickAddWidget({super.key, required this.config});
  @override
  State<LineClickAddWidget> createState() => _LineClickState();
}

class _LineClickState extends State<LineClickAddWidget> {
  late List<Offset> _points;
  LineClickAddConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    final n = math.min(cfg.initialX.length, cfg.initialY.length);
    _points = List.generate(n, (i) => Offset(cfg.initialX[i], cfg.initialY[i]));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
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
          child: LayoutBuilder(
            builder: (ctx, con) {
              const padL = 52.0, padR = 12.0, padT = 16.0, padB = 28.0;
              final sz = Size(con.maxWidth, con.maxHeight);
              final plotW = sz.width - padL - padR;
              final plotH = sz.height - padT - padB;

              double xMin = 0, xMax = 10, yMin = 0, yMax = 10;
              if (_points.length >= 2) {
                xMin = _points.map((p) => p.dx).reduce(math.min);
                xMax = _points.map((p) => p.dx).reduce(math.max);
                yMin = _points.map((p) => p.dy).reduce(math.min);
                yMax = _points.map((p) => p.dy).reduce(math.max);
                final xPad = (xMax - xMin) * 0.15 + 1;
                final yPad = (yMax - yMin) * 0.15 + 1;
                xMin -= xPad;
                xMax += xPad;
                yMin -= yPad;
                yMax += yPad;
              }

              return GestureDetector(
                onTapDown: (d) {
                  final tx = (d.localPosition.dx - padL) / plotW;
                  final ty = 1 - (d.localPosition.dy - padT) / plotH;
                  if (tx < 0 || tx > 1 || ty < 0 || ty > 1) return;
                  final dataX = xMin + tx * (xMax - xMin);
                  final dataY = yMin + ty * (yMax - yMin);
                  setState(() {
                    _points.add(Offset(dataX, dataY));
                    _points.sort((a, b) => a.dx.compareTo(b.dx));
                  });
                  cfg.onPointAdded?.call(dataX, dataY);
                },
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _LineClickPainter(
                          cfg: cfg,
                          points: _points,
                          xMin: xMin,
                          xMax: xMax,
                          yMin: yMin,
                          yMax: yMax,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 12,
                      child: GestureDetector(
                        onTap: () => setState(() => _points.clear()),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: cfg.theme.tooltipBackgroundColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Clear',
                            style: cfg.theme.typography.tooltipStyle.copyWith(
                              color: cfg.theme.tooltipTextColor,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: padL + 6,
                      child: Text(
                        'Tap to add points (${_points.length})',
                        style: cfg.theme.typography.axisLabelStyle.copyWith(
                          color: cfg.theme.axisLabelColor.withValues(
                            alpha: 0.5,
                          ),
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LineClickPainter extends ChartPainterBase {
  final LineClickAddConfig cfg;
  final List<Offset> points;
  final double xMin, xMax, yMin, yMax;
  _LineClickPainter({
    required this.cfg,
    required this.points,
    required this.xMin,
    required this.xMax,
    required this.yMin,
    required this.yMax,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _LineClickPainter o) =>
      o.points.length != points.length;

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
      dataMinX: xMin,
      dataMaxX: xMax,
      dataMinY: yMin,
      dataMaxY: yMax,
    );

    final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
    _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(1));

    final xTicks = ChartDataProcessor.niceYTicks(xMin, xMax);
    for (final t in xTicks) {
      final x = vp.toCanvasX(t);
      final tp = textPainterCache.get(
        t.toStringAsFixed(1),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, padT + plotH + 4));
    }

    final color = theme.seriesColor(0);
    final canvasPts = points.map((p) => vp.toCanvas(p.dx, p.dy)).toList();

    if (canvasPts.length >= 2) {
      canvas.drawPath(
        _smoothPath(canvasPts),
        paintCache.stroke(color, 2.2)..isAntiAlias = true,
      );
    }
    for (final cp in canvasPts) {
      canvas.drawCircle(
        cp,
        5,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.drawCircle(
        cp,
        5,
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
// 10. DYNAMIC TIME SERIES (live-updating sliding window)
// ═══════════════════════════════════════════════════════════════════════════
