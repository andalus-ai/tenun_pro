part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 6. 100% NORMALIZED STACKED BAR
// ═══════════════════════════════════════════════════════════════════════════
/// All bars normalised to 100 %. Y-axis shows percentages.
///
/// JSON:
/// ```json
/// { "type": "barNormalized",
///   "categories": ["Jan","Feb","Mar"],
///   "series": [
///     {"name":"A","data":[100,130,90]},
///     {"name":"B","data":[80, 60,100]},
///     {"name":"C","data":[50, 90, 70]}
///   ]}
/// ```
class BarNormalizedConfig extends BaseChartConfig {
  final List<String> categories;
  final bool showPercentLabels;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarNormalizedConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.showPercentLabels = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barNormalized);

  @override
  Widget buildChart() => _BarNormalizedWidget(config: this);

  factory BarNormalizedConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return BarNormalizedConfig(
      categories: cats,
      series: s,
      showPercentLabels: j['showPercentLabels'] as bool? ?? true,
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
    'showPercentLabels': showPercentLabels,
  };
}

class _BarNormalizedWidget extends StatefulWidget {
  final BarNormalizedConfig config;
  const _BarNormalizedWidget({required this.config});
  @override
  State<_BarNormalizedWidget> createState() => _BarNormState();
}

class _BarNormState extends State<_BarNormalizedWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  BarNormalizedConfig get cfg => widget.config;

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
  void didUpdateWidget(covariant _BarNormalizedWidget oldWidget) {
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
            painter: _BarNormPainter(
              cfg: cfg,
              progress: _anim.value,
              dataSignature: _dataSignature,
            ),
          ),
        ),
      ),
      _legend(),
    ],
  );

  Widget _legend() => Padding(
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

class _BarNormPainter extends ChartPainterBase {
  final BarNormalizedConfig cfg;
  final double progress;
  final String dataSignature;
  _BarNormPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _BarNormPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    final ns = cfg.series.length;
    if (n == 0 || ns == 0) return;
    const padL = 48.0, padR = 12.0, padT = 24.0, padB = 28.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    final slotW = plotW / n;
    final barW = slotW * 0.6;

    // Y ticks 0 – 100 %
    for (int pct = 0; pct <= 100; pct += 20) {
      final y = padT + plotH * (1 - pct / 100.0);
      canvas.drawLine(
        Offset(padL, y),
        Offset(padL + plotW, y),
        paintCache.stroke(theme.gridColor, 0.5),
      );
      final tp = textPainterCache.get(
        '$pct%',
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
        align: TextAlign.right,
        maxWidth: 38,
      );
      tp.paint(canvas, Offset(padL - tp.width - 4, y - tp.height / 2));
    }

    for (int ci = 0; ci < n; ci++) {
      // Compute totals
      double total = 0;
      for (final s in cfg.series) {
        if (s.data != null && ci < s.data!.length) {
          total += (s.data![ci] as num).toDouble();
        }
      }
      if (total == 0) continue;

      final cx = padL + (ci + 0.5) * slotW;
      final barX = cx - barW / 2;
      double stackY = padT + plotH;

      for (int si = 0; si < ns; si++) {
        final s = cfg.series[si];
        if (s.data == null || ci >= s.data!.length) continue;
        final val = (s.data![ci] as num).toDouble();
        final pct = val / total;
        final segH = pct * plotH * progress;
        final color = theme.seriesColor(si, explicitColor: s.color);
        final isTop = si == ns - 1;
        final rect = Rect.fromLTWH(barX, stackY - segH, barW, segH);
        if (isTop) {
          _drawRoundedTopRect(
            canvas,
            rect,
            4,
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

        if (cfg.showPercentLabels && segH > 16) {
          final tp = textPainterCache.get(
            '${(pct * 100).toStringAsFixed(0)}%',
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
