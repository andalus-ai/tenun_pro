part of '../line_area_variants.dart';

class DynamicTimeSeriesConfig extends BaseChartConfig {
  final int windowSize;
  final Duration updateInterval;
  final double Function()? dataGenerator;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  DynamicTimeSeriesConfig({
    this.windowSize = 60,
    this.updateInterval = const Duration(milliseconds: 500),
    this.dataGenerator,
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.dynamicTimeSeries, series: const []);

  @override
  Widget buildChart() => DynamicTimeSeriesWidget(config: this);

  factory DynamicTimeSeriesConfig.fromJson(Map<String, dynamic> j) =>
      DynamicTimeSeriesConfig(
        windowSize: (j['windowSize'] as num?)?.toInt() ?? 60,
        updateInterval: Duration(
          milliseconds: (j['updateIntervalMs'] as num?)?.toInt() ?? 500,
        ),
        title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      );
  @override
  Map<String, dynamic> toJson() => {
    ..._lineVariantBaseJson(this),
    'windowSize': windowSize,
    'updateIntervalMs': updateInterval.inMilliseconds,
    'hasDataGenerator': dataGenerator != null,
  };
}

class DynamicTimeSeriesWidget extends StatefulWidget {
  final DynamicTimeSeriesConfig config;
  const DynamicTimeSeriesWidget({super.key, required this.config});
  @override
  State<DynamicTimeSeriesWidget> createState() => _DynTSState();
}

class _DynTSState extends State<DynamicTimeSeriesWidget> {
  final List<double> _data = [];
  final _rand = math.Random();
  double _last = 50.0;
  late dynamic _timer; // Timer

  DynamicTimeSeriesConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    // Pre-fill with initial data
    for (int i = 0; i < cfg.windowSize; i++) {
      _addPoint();
    }
    _timer = Stream.periodic(cfg.updateInterval).listen((_) {
      if (mounted) setState(() => _addPoint());
    });
  }

  void _addPoint() {
    final newVal = cfg.dataGenerator != null
        ? cfg.dataGenerator!()
        : _last + (_rand.nextDouble() - 0.48) * 4;
    _last = newVal.clamp(0.0, 100.0);
    _data.add(_last);
    if (_data.length > cfg.windowSize) _data.removeAt(0);
  }

  @override
  void dispose() {
    (_timer as dynamic).cancel();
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
            painter: _DynTSPainter(cfg: cfg, data: List.from(_data)),
          ),
        ),
      ),
    ],
  );
}

class _DynTSPainter extends ChartPainterBase {
  final DynamicTimeSeriesConfig cfg;
  final List<double> data;
  _DynTSPainter({required this.cfg, required this.data})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _DynTSPainter o) =>
      o.data.length != data.length ||
      (data.isNotEmpty && o.data.last != data.last);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 24.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    double yMin = data.reduce(math.min) - 2;
    double yMax = data.reduce(math.max) + 2;
    final vp = ChartViewport(
      left: padL,
      top: padT,
      right: padL + plotW,
      bottom: padT + plotH,
      dataMinX: 0,
      dataMaxX: (data.length - 1).toDouble(),
      dataMinY: yMin,
      dataMaxY: yMax,
    );

    final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
    _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(0));

    final color = theme.seriesColor(0);
    final pts = List.generate(
      data.length,
      (i) => Offset(vp.toCanvasX(i.toDouble()), vp.toCanvasY(data[i])),
    );

    // Area
    final areaPath = Path.from(_smoothPath(pts))
      ..lineTo(pts.last.dx, padT + plotH)
      ..lineTo(pts.first.dx, padT + plotH)
      ..close();
    canvas.drawPath(
      areaPath,
      Paint()
        ..color = color.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Line
    canvas.drawPath(
      _smoothPath(pts),
      paintCache.stroke(color, 1.8)..isAntiAlias = true,
    );

    // Latest value dot
    canvas.drawCircle(
      pts.last,
      4,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Latest value label
    final tp = textPainterCache.get(
      data.last.toStringAsFixed(1),
      theme.typography.axisLabelStyle.copyWith(
        color: color,
        fontSize: 9.5,
        fontWeight: TenunFontWeight.bold,
      ),
    );
    tp.paint(canvas, Offset(pts.last.dx + 5, pts.last.dy - tp.height / 2));

    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(Offset(padL, padT), Offset(padL, padT + plotH), axisPaint);
  }
}
