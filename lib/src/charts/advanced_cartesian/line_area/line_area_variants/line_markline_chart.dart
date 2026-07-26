part of '../line_area_variants.dart';

class MarkLine {
  final String label;
  final double? value; // fixed Y value; null = auto (mean/min/max)
  final String type; // 'average' | 'min' | 'max' | 'fixed'
  final String? color;
  final bool dashed;
  const MarkLine({
    required this.label,
    this.value,
    this.type = 'fixed',
    this.color,
    this.dashed = true,
  });
  factory MarkLine.fromJson(Map<String, dynamic> j) => MarkLine(
    label: j['label']?.toString() ?? '',
    value: (j['value'] as num?)?.toDouble(),
    type: j['type']?.toString() ?? 'fixed',
    color: j['color']?.toString(),
    dashed: j['dashed'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'label': label,
    if (value != null) 'value': value,
    'type': type,
    if (color != null) 'color': color,
    'dashed': dashed,
  };
}

class LineMarklineConfig extends BaseChartConfig {
  final List<String> categories;
  final List<MarkLine> marklines;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  LineMarklineConfig({
    this.categories = const [],
    required super.series,
    this.marklines = const [],
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.lineMarkline);

  @override
  Widget buildChart() => _LineMarklineWidget(config: this);

  factory LineMarklineConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = (j['series'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Series.fromJson)
        .toList();
    final ml = (j['marklines'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(MarkLine.fromJson)
        .toList();
    return LineMarklineConfig(
      categories: cats,
      series: s,
      marklines: ml,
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
    'marklines': marklines.map((markline) => markline.toJson()).toList(),
  };
}

class _LineMarklineWidget extends StatefulWidget {
  final LineMarklineConfig config;
  const _LineMarklineWidget({required this.config});
  @override
  State<_LineMarklineWidget> createState() => _LineMLState();
}

class _LineMLState extends State<_LineMarklineWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  LineMarklineConfig get cfg => widget.config;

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
            painter: _LineMLPainter(cfg: cfg, progress: _anim.value),
          ),
        ),
      ),
    ],
  );
}

class _LineMLPainter extends ChartPainterBase {
  final LineMarklineConfig cfg;
  final double progress;
  _LineMLPainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _LineMLPainter o) => o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.series.isEmpty) return;
    const padL = 52.0, padR = 12.0, padT = 16.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;

    final allVals = cfg.series
        .expand((s) => (s.data ?? []).map((v) => (v as num).toDouble()))
        .toList();
    if (allVals.isEmpty) return;
    double yMin = allVals.reduce(math.min), yMax = allVals.reduce(math.max);
    final yPad = (yMax - yMin) * 0.12;
    yMin -= yPad;
    yMax += yPad;

    final n = cfg.series.first.data?.length ?? 0;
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

    final ticks = ChartDataProcessor.niceYTicks(yMin, yMax);
    _drawYGrid(canvas, vp, ticks, this, (t) => t.toStringAsFixed(0));

    // Series lines
    for (int si = 0; si < cfg.series.length; si++) {
      final s = cfg.series[si];
      final vals = (s.data ?? []).map((v) => (v as num).toDouble()).toList();
      final color = theme.seriesColor(si, explicitColor: s.color);
      final pts = List.generate(
        vals.length,
        (i) => Offset(
          vp.toCanvasX(i.toDouble()),
          vp.toCanvasY(yMin + (vals[i] - yMin) * progress),
        ),
      );
      canvas.drawPath(
        _smoothPath(pts),
        paintCache.stroke(color, 2.2)..isAntiAlias = true,
      );
      for (final p in pts) {
        canvas.drawCircle(
          p,
          3,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
      }
    }

    // Mark-lines
    final seriesVals = cfg.series.isNotEmpty
        ? (cfg.series.first.data ?? [])
              .map((v) => (v as num).toDouble())
              .toList()
        : <double>[];

    for (final ml in cfg.marklines) {
      double mlVal;
      switch (ml.type) {
        case 'average':
          mlVal = seriesVals.isEmpty
              ? 0
              : seriesVals.reduce((a, b) => a + b) / seriesVals.length;
        case 'min':
          mlVal = seriesVals.isEmpty ? 0 : seriesVals.reduce(math.min);
        case 'max':
          mlVal = seriesVals.isEmpty ? 0 : seriesVals.reduce(math.max);
        default:
          mlVal = ml.value ?? 0;
      }
      final mlY = vp.toCanvasY(mlVal);
      if (mlY < padT || mlY > padT + plotH) continue;

      Color mlColor;
      try {
        mlColor = ml.color != null ? colorCache.resolve(ml.color!) : Colors.red;
      } catch (_) {
        mlColor = Colors.red;
      }

      if (ml.dashed) {
        drawDashedLine(
          canvas,
          Offset(padL, mlY),
          Offset(padL + plotW, mlY),
          paintCache.stroke(mlColor, 1.5),
        );
      } else {
        canvas.drawLine(
          Offset(padL, mlY),
          Offset(padL + plotW, mlY),
          paintCache.stroke(mlColor, 1.5),
        );
      }

      final tp = textPainterCache.get(
        '${ml.label}: ${mlVal.toStringAsFixed(1)}',
        theme.typography.axisLabelStyle.copyWith(
          color: mlColor,
          fontSize: 9,
          fontWeight: TenunFontWeight.w600,
        ),
      );
      tp.paint(
        canvas,
        Offset(padL + plotW - tp.width - 4, mlY - tp.height - 2),
      );
    }

    // X labels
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
          Offset(vp.toCanvasX(i.toDouble()) - tp.width / 2, padT + plotH + 4),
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
// 5. LOG AXIS CHART
// ═══════════════════════════════════════════════════════════════════════════
