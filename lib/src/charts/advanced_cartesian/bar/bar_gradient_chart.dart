part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 3. BAR WITH GRADIENT + CLICK SELECTION
// ═══════════════════════════════════════════════════════════════════════════
/// Each bar is filled with a vertical gradient. Clicking a bar selects it
/// (highlighted with a brighter gradient + border). Fires [onBarTap].
///
/// JSON:
/// ```json
/// { "type": "barGradient",
///   "categories": ["Q1","Q2","Q3","Q4"],
///   "gradientStart": "#42A5F5", "gradientEnd": "#0D47A1",
///   "series": [{ "data": [120,200,150,80] }] }
/// ```
class BarGradientChartConfig extends BaseChartConfig {
  final List<String> categories;
  final String gradientStart;
  final String gradientEnd;
  final double barWidthRatio;
  final bool showValues;
  final void Function(int index, double value)? onBarTap;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarGradientChartConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.gradientStart = '#42A5F5',
    this.gradientEnd = '#0D47A1',
    this.barWidthRatio = 0.6,
    this.showValues = true,
    this.onBarTap,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barGradient);

  @override
  Widget buildChart() => BarGradientWidget(config: this);

  factory BarGradientChartConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarGradientChartConfig(
      categories: cats,
      series: s,
      gradientStart: j['gradientStart']?.toString() ?? '#42A5F5',
      gradientEnd: j['gradientEnd']?.toString() ?? '#0D47A1',
      barWidthRatio: _readDouble(j['barWidthRatio'], 0.6),
      showValues: j['showValues'] as bool? ?? true,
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
    'barWidthRatio': barWidthRatio,
    'showValues': showValues,
  };
}

class BarGradientWidget extends StatefulWidget {
  final BarGradientChartConfig config;
  const BarGradientWidget({super.key, required this.config});
  @override
  State<BarGradientWidget> createState() => _BarGradientState();
}

class _BarGradientState extends State<BarGradientWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  int _selected = -1;
  late String _dataSignature;
  BarGradientChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(BarGradientWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _selected = -1;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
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
              final sz = Size(con.maxWidth, con.maxHeight);
              final n = cfg.categories.length;
              final slotW = n > 0 ? (sz.width - 56.0) / n : 1.0;
              return GestureDetector(
                onTapDown: (d) {
                  final idx = ((d.localPosition.dx - 40) / slotW).floor().clamp(
                    0,
                    n - 1,
                  );
                  setState(() => _selected = _selected == idx ? -1 : idx);
                  final d2 = cfg.series.firstOrNull?.data;
                  if (d2 != null && idx < d2.length) {
                    cfg.onBarTap?.call(idx, (d2[idx] as num).toDouble());
                  }
                },
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _BarGradientPainter(
                      cfg: cfg,
                      progress: _anim.value,
                      selected: _selected,
                      dataSignature: _dataSignature,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BarGradientPainter extends ChartPainterBase {
  final BarGradientChartConfig cfg;
  final double progress;
  final int selected;
  final String dataSignature;
  _BarGradientPainter({
    required this.cfg,
    required this.progress,
    required this.selected,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarGradientPainter o) =>
      o.progress != progress ||
      o.selected != selected ||
      o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    const padL = 48.0, padR = 12.0, padT = 24.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final slotW = plotW / n;
    final barW = slotW * cfg.barWidthRatio;

    Color cStart, cEnd;
    try {
      cStart = colorCache.resolve(cfg.gradientStart);
    } catch (_) {
      cStart = Colors.blue;
    }
    try {
      cEnd = colorCache.resolve(cfg.gradientEnd);
    } catch (_) {
      cEnd = Colors.indigo;
    }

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

    double toY(double v) => padT + plotH * (1 - v / maxVal * progress);

    final ticks = ChartDataProcessor.niceYTicks(0, maxVal / 1.1);
    for (final t in ticks) {
      final y = padT + plotH * (1 - t / maxVal);
      canvas.drawLine(
        Offset(padL, y),
        Offset(padL + plotW, y),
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
      tp.paint(canvas, Offset(padL - tp.width - 4, y - tp.height / 2));
    }

    for (int ci = 0; ci < n; ci++) {
      final val =
          cfg.series.first.data != null && ci < cfg.series.first.data!.length
          ? (cfg.series.first.data![ci] as num).toDouble()
          : 0.0;
      final cx = padL + (ci + 0.5) * slotW;
      final barX = cx - barW / 2;
      final y = toY(val);
      final isSel = ci == selected;

      final rect = Rect.fromLTWH(barX, y, barW, padT + plotH - y);
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isSel
            ? [
                Color.lerp(cStart, Colors.white, 0.3)!,
                Color.lerp(cEnd, Colors.white, 0.1)!,
              ]
            : [cStart, cEnd],
      ).createShader(rect);

      _drawRoundedTopRect(
        canvas,
        rect,
        4,
        Paint()
          ..shader = gradient
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      if (isSel) {
        _drawRoundedTopRect(
          canvas,
          rect,
          4,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..isAntiAlias = true,
        );
      }

      if (cfg.showValues) {
        final tp = textPainterCache.get(
          val.toStringAsFixed(0),
          (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
              .copyWith(
                color: isSel ? cEnd : theme.titleColor,
                fontSize: 9.5,
                fontWeight: isSel
                    ? (TenunFontWeight.bold as TenunFontWeight?)
                    : (TenunFontWeight.normal as TenunFontWeight?),
              ),
        );
        tp.paint(canvas, Offset(cx - tp.width / 2, y - tp.height - 2));
      }

      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: isSel ? cEnd : theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      lbl.paint(canvas, Offset(cx - lbl.width / 2, padT + plotH + 4));
    }

    canvas.drawLine(
      Offset(padL, padT + plotH),
      Offset(padL + plotW, padT + plotH),
      axisPaint,
    );
    canvas.drawLine(Offset(padL, padT), Offset(padL, padT + plotH), axisPaint);
  }
}
