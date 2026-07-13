part of '../line_area_variants.dart';

///   "series": [{ "name":"Temperature","data":[30,-10,80,120,60,20,-5] }] }
/// ```
class AreaPieceThreshold {
  final double value;
  final String color;
  const AreaPieceThreshold({required this.value, required this.color});
  factory AreaPieceThreshold.fromJson(Map<String, dynamic> j) =>
      AreaPieceThreshold(
        value: _readDouble(j['value']),
        color: j['color']?.toString() ?? '#42A5F5',
      );

  Map<String, dynamic> toJson() => {'value': value, 'color': color};
}

class AreaPiecesChartConfig extends BaseChartConfig {
  final List<AreaPieceThreshold> thresholds;
  final List<String> categories;
  final double fillOpacity;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  AreaPiecesChartConfig({
    required this.thresholds,
    this.categories = const [],
    required super.series,
    this.theme = ChartTheme.light,
    this.fillOpacity = 0.35,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.areaPieces);

  @override
  Widget buildChart() => _AreaPiecesWidget(config: this);

  factory AreaPiecesChartConfig.fromJson(Map<String, dynamic> j) {
    final thresh = (j['thresholds'] as List? ?? [])
        .whereType<Map>()
        .map(
          (item) =>
              AreaPieceThreshold.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (j['series'] as List? ?? [])
        .whereType<Map>()
        .map((series) => Series.fromJson(Map<String, dynamic>.from(series)))
        .toList();
    return AreaPiecesChartConfig(
      thresholds: thresh,
      categories: cats,
      series: s,
      fillOpacity: (j['fillOpacity'] as num?)?.toDouble() ?? 0.35,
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
    'thresholds': thresholds.map((threshold) => threshold.toJson()).toList(),
    'categories': categories,
    'fillOpacity': fillOpacity,
  };
}

class _AreaPiecesWidget extends StatefulWidget {
  final AreaPiecesChartConfig config;
  const _AreaPiecesWidget({required this.config});
  @override
  State<_AreaPiecesWidget> createState() => _AreaPiecesState();
}

class _AreaPiecesState extends State<_AreaPiecesWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  AreaPiecesChartConfig get cfg => widget.config;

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
  void didUpdateWidget(_AreaPiecesWidget oldWidget) {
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
            painter: _AreaPiecesPainter(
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

class _AreaPiecesPainter extends ChartPainterBase {
  final AreaPiecesChartConfig cfg;
  final double progress;
  final String dataSignature;
  _AreaPiecesPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _AreaPiecesPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.series.isEmpty) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    final vals = (cfg.series.first.data ?? [])
        .map((v) => (v as num).toDouble())
        .toList();
    if (vals.isEmpty) return;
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
      dataMaxX: n.toDouble() - 1,
      dataMinY: yMin,
      dataMaxY: yMax,
    );

    final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
    _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(0));

    // Build points
    final pts = List.generate(
      n,
      (i) => Offset(
        vp.toCanvasX(i.toDouble()),
        vp.toCanvasY(yMin + (vals[i] - yMin) * progress),
      ),
    );

    // Sort thresholds ascending
    final sorted = [...cfg.thresholds]
      ..sort((a, b) => a.value.compareTo(b.value));

    // Clip + fill each threshold band
    for (int ti = 0; ti < sorted.length; ti++) {
      final lower = ti == 0 ? -1e18 : sorted[ti - 1].value;
      final upper = sorted[ti].value;
      Color c;
      try {
        c = colorCache.resolve(sorted[ti].color);
      } catch (_) {
        c = Colors.blue;
      }

      // Fill band: clip canvas to [lower, upper] Y band
      final clipTop = vp.toCanvasY(math.min(yMax, upper));
      final clipBot = vp.toCanvasY(math.max(yMin, lower));
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(padL, clipTop, padL + plotW, clipBot));

      final areaPath = _smoothPath(pts)
        ..lineTo(pts.last.dx, padT + plotH)
        ..lineTo(pts.first.dx, padT + plotH)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()
          ..color = c.withValues(alpha: cfg.fillOpacity)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
      canvas.restore();
    }

    // Line stroke on top
    canvas.drawPath(
      _smoothPath(pts),
      paintCache.stroke(theme.seriesColor(0), 1.8)..isAntiAlias = true,
    );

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
        tp.paint(canvas, Offset(pts[i].dx - tp.width / 2, padT + plotH + 4));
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
// 2. LINE WITH GRADIENT STROKE / FILL
// ═══════════════════════════════════════════════════════════════════════════
