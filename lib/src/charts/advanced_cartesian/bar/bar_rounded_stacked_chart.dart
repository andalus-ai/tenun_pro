part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 5. STACKED BAR WITH ROUNDED CORNERS
// ═══════════════════════════════════════════════════════════════════════════
/// Stacked column chart where only the topmost segment has rounded corners.
///
/// JSON:
/// ```json
/// { "type": "barRounded", "cornerRadius": 6,
///   "categories": ["Jan","Feb","Mar"],
///   "series": [
///     {"name":"A","data":[100,130,90]},
///     {"name":"B","data":[80,60,100]},
///     {"name":"C","data":[50,90,70]}
///   ]}
/// ```
class BarRoundedStackedConfig extends BaseChartConfig {
  final List<String> categories;
  final double cornerRadius;
  final bool showValues;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarRoundedStackedConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.cornerRadius = 6.0,
    this.showValues = false,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barRounded);

  @override
  Widget buildChart() => _BarRoundedWidget(config: this);

  factory BarRoundedStackedConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarRoundedStackedConfig(
      categories: cats,
      series: s,
      cornerRadius: _readDouble(j['cornerRadius'], 6.0),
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
    'cornerRadius': cornerRadius,
    'showValues': showValues,
  };
}

class _BarRoundedWidget extends StatefulWidget {
  final BarRoundedStackedConfig config;
  const _BarRoundedWidget({required this.config});
  @override
  State<_BarRoundedWidget> createState() => _BarRoundedState();
}

class _BarRoundedState extends State<_BarRoundedWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  int _hovIdx = -1;
  BarRoundedStackedConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _BarRoundedWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _hovIdx = -1;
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
        child: MouseRegion(
          onHover: (e) {
            final n = cfg.categories.length;
            if (n == 0) return;
            setState(
              () => _hovIdx =
                  ((e.localPosition.dx - 48) /
                          ((MediaQuery.of(context).size.width - 60) / n))
                      .floor()
                      .clamp(0, n - 1),
            );
          },
          onExit: (_) => setState(() => _hovIdx = -1),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _BarRoundedPainter(
                cfg: cfg,
                progress: _anim.value,
                hovIdx: _hovIdx,
                dataSignature: _dataSignature,
              ),
            ),
          ),
        ),
      ),
      _buildLegend(),
    ],
  );

  Widget _buildLegend() => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(
      spacing: 12,
      alignment: WrapAlignment.center,
      children: cfg.series.asMap().entries.map((e) {
        final color = cfg.theme.seriesColor(
          e.key,
          explicitColor: e.value.color,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, color: color),
            const SizedBox(width: 4),
            Text(
              e.value.name ?? 'S${e.key + 1}',
              style: cfg.theme.typography.legendStyle.copyWith(
                color: cfg.theme.legendTextColor,
              ),
            ),
          ],
        );
      }).toList(),
    ),
  );
}

class _BarRoundedPainter extends ChartPainterBase {
  final BarRoundedStackedConfig cfg;
  final double progress;
  final int hovIdx;
  final String dataSignature;
  _BarRoundedPainter({
    required this.cfg,
    required this.progress,
    required this.hovIdx,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarRoundedPainter o) =>
      o.progress != progress ||
      o.hovIdx != hovIdx ||
      o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    final ns = cfg.series.length;
    if (n == 0 || ns == 0) return;
    const padL = 48.0, padR = 12.0, padT = 24.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final slotW = plotW / n;
    const barWRatio = 0.6;
    final barW = slotW * barWRatio;

    // Total stacked max
    double maxTotal = 0;
    for (int ci = 0; ci < n; ci++) {
      double total = 0;
      for (final s in cfg.series) {
        if (s.data != null && ci < s.data!.length) {
          total += (s.data![ci] as num).toDouble();
        }
      }
      if (total > maxTotal) maxTotal = total;
    }
    if (maxTotal == 0) return;
    maxTotal *= 1.1;

    final ticks = ChartDataProcessor.niceYTicks(0, maxTotal / 1.1);
    for (final t in ticks) {
      final y = padT + plotH * (1 - t / maxTotal);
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
        maxWidth: 42,
      );
      tp.paint(canvas, Offset(padL - tp.width - 4, y - tp.height / 2));
    }

    for (int ci = 0; ci < n; ci++) {
      final cx = padL + (ci + 0.5) * slotW;
      final barX = cx - barW / 2;
      double stackY = padT + plotH; // bottom
      final isHov = ci == hovIdx;

      for (int si = 0; si < ns; si++) {
        final s = cfg.series[si];
        if (s.data == null || ci >= s.data!.length) continue;
        final val = (s.data![ci] as num).toDouble();
        final segH = (val / maxTotal) * plotH * progress;
        final color = theme
            .seriesColor(si, explicitColor: s.color)
            .withValues(alpha: isHov ? 0.9 : 1.0);

        final isTop = si == ns - 1;
        final rect = Rect.fromLTWH(barX, stackY - segH, barW, segH);

        if (isTop) {
          _drawRoundedTopRect(
            canvas,
            rect,
            cfg.cornerRadius,
            Paint()
              ..color = color
              ..style = PaintingStyle.fill
              ..isAntiAlias = true,
          );
        } else {
          canvas.drawRect(
            rect,
            Paint()
              ..color = color
              ..style = PaintingStyle.fill
              ..isAntiAlias = true,
          );
        }

        if (cfg.showValues && segH > 14) {
          final tp = textPainterCache.get(
            val.toStringAsFixed(0),
            (theme.typography.dataLabelStyle ?? theme.typography.axisLabelStyle)
                .copyWith(color: Colors.white, fontSize: 8.5),
          );
          tp.paint(
            canvas,
            Offset(cx - tp.width / 2, stackY - segH + (segH - tp.height) / 2),
          );
        }

        stackY -= segH;
      }

      final lbl = textPainterCache.get(
        cfg.categories[ci],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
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
