part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 9. BRUSH SELECT ON BAR CHART
// ═══════════════════════════════════════════════════════════════════════════
/// Bar chart with a drag-to-select horizontal brush overlay.
/// Selected bars are highlighted; [onBrushChange] fires with selected indices.
///
/// JSON:
/// ```json
/// { "type": "barBrush",
///   "categories": ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug"],
///   "series": [{ "data": [120,200,150,80,70,110,130,90] }] }
/// ```
class BarBrushConfig extends BaseChartConfig {
  final List<String> categories;
  final bool showValues;
  final void Function(int startIdx, int endIdx)? onBrushChange;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarBrushConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.showValues = false,
    this.onBrushChange,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barBrush);

  @override
  Widget buildChart() => BarBrushWidget(config: this);

  factory BarBrushConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarBrushConfig(
      categories: cats,
      series: s,
      showValues: j['showValues'] as bool? ?? false,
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

class BarBrushWidget extends StatefulWidget {
  final BarBrushConfig config;
  const BarBrushWidget({super.key, required this.config});
  @override
  State<BarBrushWidget> createState() => _BarBrushState();
}

class _BarBrushState extends State<BarBrushWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  double? _brushStart, _brushEnd;
  BarBrushConfig get cfg => widget.config;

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
  void didUpdateWidget(covariant BarBrushWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _brushStart = null;
      _brushEnd = null;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int _xToIdx(double x, double plotL, double slotW) =>
      ((x - plotL) / slotW).floor().clamp(0, cfg.categories.length - 1);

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
              final sz = Size(con.maxWidth, con.maxHeight);
              const padL = 48.0;
              final plotW = sz.width - padL - 12.0;
              final n = cfg.categories.length;
              final slotW = n > 0 ? plotW / n : 1.0;
              return GestureDetector(
                onPanStart: (d) {
                  setState(() {
                    _brushStart = d.localPosition.dx;
                    _brushEnd = null;
                  });
                },
                onPanUpdate: (d) {
                  setState(() {
                    _brushEnd = d.localPosition.dx;
                  });
                  if (_brushStart != null && _brushEnd != null) {
                    final si = _xToIdx(
                      math.min(_brushStart!, _brushEnd!),
                      padL,
                      slotW,
                    );
                    final ei = _xToIdx(
                      math.max(_brushStart!, _brushEnd!),
                      padL,
                      slotW,
                    );
                    cfg.onBrushChange?.call(si, ei);
                  }
                },
                onPanEnd: (_) => setState(() {}),
                onTap: () => setState(() {
                  _brushStart = null;
                  _brushEnd = null;
                }),
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _BarBrushPainter(
                          cfg: cfg,
                          progress: _anim.value,
                          brushStart: _brushStart,
                          brushEnd: _brushEnd,
                          plotLeft: padL,
                          slotW: slotW,
                          dataSignature: _dataSignature,
                        ),
                      ),
                    ),
                    if (_brushStart != null && _brushEnd != null)
                      Positioned(
                        top: 8,
                        right: 12,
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
                            'Selected: ${_xToIdx(math.min(_brushStart!, _brushEnd!), padL, slotW) + 1}'
                            '–${_xToIdx(math.max(_brushStart!, _brushEnd!), padL, slotW) + 1}',
                            style: cfg.theme.typography.tooltipStyle.copyWith(
                              color: cfg.theme.tooltipTextColor,
                              fontSize: 10,
                            ),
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

class _BarBrushPainter extends ChartPainterBase {
  final BarBrushConfig cfg;
  final double progress;
  final double? brushStart, brushEnd;
  final double plotLeft, slotW;
  final String dataSignature;
  _BarBrushPainter({
    required this.cfg,
    required this.progress,
    required this.brushStart,
    required this.brushEnd,
    required this.plotLeft,
    required this.slotW,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarBrushPainter o) =>
      o.progress != progress ||
      o.brushStart != brushStart ||
      o.brushEnd != brushEnd ||
      o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    const padT = 24.0, padB = 28.0, padR = 12.0;
    final plotW = size.width - plotLeft - padR;
    final plotH = size.height - padT - padB;

    double maxVal = 0;
    for (final s in cfg.series) {
      for (final v in s.data ?? []) {
        final d = (v as num).toDouble();
        if (d > maxVal) {
          maxVal = d;
        }
      }
    }
    if (maxVal == 0) return;
    maxVal *= 1.1;

    // Brush range
    int brushSI = -1, brushEI = -1;
    if (brushStart != null && brushEnd != null) {
      brushSI = ((math.min(brushStart!, brushEnd!) - plotLeft) / slotW)
          .floor()
          .clamp(0, n - 1);
      brushEI = ((math.max(brushStart!, brushEnd!) - plotLeft) / slotW)
          .floor()
          .clamp(0, n - 1);
    }

    final ticks = ChartDataProcessor.niceYTicks(0, maxVal / 1.1);
    for (final t in ticks) {
      final y = padT + plotH * (1 - t / maxVal);
      canvas.drawLine(
        Offset(plotLeft, y),
        Offset(plotLeft + plotW, y),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        t.toStringAsFixed(0),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
        align: TextAlign.right,
        maxWidth: 40,
      );
      tp.paint(canvas, Offset(plotLeft - tp.width - 4, y - tp.height / 2));
    }

    final barW = slotW * 0.6;
    for (int ci = 0; ci < n; ci++) {
      final val =
          cfg.series.first.data != null && ci < cfg.series.first.data!.length
          ? (cfg.series.first.data![ci] as num).toDouble()
          : 0.0;
      final cx = plotLeft + (ci + 0.5) * slotW;
      final barX = cx - barW / 2;
      final y = padT + plotH * (1 - val / maxVal * progress);
      final isSelected = brushSI >= 0 && ci >= brushSI && ci <= brushEI;
      final color = isSelected
          ? theme.seriesColor(0).withValues(alpha: 1.0)
          : theme.seriesColor(0).withValues(alpha: 0.35);

      _drawRoundedTopRect(
        canvas,
        Rect.fromLTWH(barX, y, barW, padT + plotH - y),
        3,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      lbl.paint(canvas, Offset(cx - lbl.width / 2, padT + plotH + 4));
    }

    // Brush overlay
    if (brushStart != null && brushEnd != null) {
      final bx = math.min(brushStart!, brushEnd!);
      final bw = (brushEnd! - brushStart!).abs();
      canvas.drawRect(
        Rect.fromLTWH(bx, padT, bw, plotH),
        Paint()
          ..color = theme.palette.colorObjectAt(0).withValues(alpha: 0.1)
          ..style = PaintingStyle.fill,
      );
      canvas.drawRect(
        Rect.fromLTWH(bx, padT, bw, plotH),
        Paint()
          ..color = theme.palette.colorObjectAt(0).withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    canvas.drawLine(
      Offset(plotLeft, padT + plotH),
      Offset(plotLeft + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(
      Offset(plotLeft, padT),
      Offset(plotLeft, padT + plotH),
      axisPaint,
    );
  }
}
