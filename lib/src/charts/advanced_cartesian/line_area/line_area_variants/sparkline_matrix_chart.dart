part of '../line_area_variants.dart';

class SparklineMatrixCell {
  final String label;
  final List<double> values;
  final String? color;
  const SparklineMatrixCell({
    required this.label,
    required this.values,
    this.color,
  });
  factory SparklineMatrixCell.fromJson(Map<String, dynamic> j) =>
      SparklineMatrixCell(
        label: j['label']?.toString() ?? '',
        values: (j['values'] as List? ?? [])
            .map<double>((v) => (v as num).toDouble())
            .toList(),
        color: j['color']?.toString(),
      );

  Map<String, dynamic> toJson() => {
    'label': label,
    'values': values,
    if (color != null) 'color': color,
  };
}

class SparklineMatrixConfig extends BaseChartConfig {
  final List<SparklineMatrixCell> cells;
  final int columns;
  final double sparklineHeight;
  final bool showTrend;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  SparklineMatrixConfig({
    required this.cells,
    this.columns = 3,
    this.sparklineHeight = 50,
    this.showTrend = true,
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.sparklineMatrix, series: const []);

  @override
  Widget buildChart() => _SparklineMatrixWidget(config: this);

  factory SparklineMatrixConfig.fromJson(Map<String, dynamic> j) {
    final cells = (j['cells'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SparklineMatrixCell.fromJson)
        .toList();
    return SparklineMatrixConfig(
      cells: cells,
      columns: (j['columns'] as num?)?.toInt() ?? 3,
      sparklineHeight: (j['sparklineHeight'] as num?)?.toDouble() ?? 50,
      showTrend: j['showTrend'] as bool? ?? true,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ..._lineVariantBaseJson(this),
    'cells': cells.map((cell) => cell.toJson()).toList(),
    'series': [
      for (final cell in cells)
        {
          'name': cell.label,
          if (cell.color != null) 'color': cell.color,
          'data': cell.values,
        },
    ],
    'columns': columns,
    'sparklineHeight': sparklineHeight,
    'showTrend': showTrend,
  };
}

class _SparklineMatrixWidget extends StatefulWidget {
  final SparklineMatrixConfig config;
  const _SparklineMatrixWidget({required this.config});
  @override
  State<_SparklineMatrixWidget> createState() => _SpkMatState();
}

class _SpkMatState extends State<_SparklineMatrixWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  SparklineMatrixConfig get cfg => widget.config;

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
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cfg.columns,
              childAspectRatio: 2.2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: cfg.cells.length,
            itemBuilder: (ctx, i) {
              final cell = cfg.cells[i];
              final vals = cell.values;
              Color color;
              try {
                color = cell.color != null
                    ? colorCache.resolve(cell.color!)
                    : cfg.theme.seriesColor(i);
              } catch (_) {
                color = cfg.theme.seriesColor(i);
              }
              final trend = vals.length >= 2 ? vals.last - vals.first : 0.0;
              return Container(
                decoration: BoxDecoration(
                  color: cfg.theme.backgroundColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cfg.theme.gridColor, width: 0.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              cell.label,
                              style: cfg.theme.typography.axisLabelStyle
                                  .copyWith(
                                    color: cfg.theme.titleColor,
                                    fontSize: 10,
                                    fontWeight: TenunFontWeight.w600,
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (cfg.showTrend)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  trend >= 0
                                      ? Icons.trending_up
                                      : Icons.trending_down,
                                  size: 13,
                                  color: trend >= 0 ? Colors.green : Colors.red,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${trend >= 0 ? '+' : ''}${trend.toStringAsFixed(1)}',
                                  style: cfg.theme.typography.axisLabelStyle
                                      .copyWith(
                                        color: trend >= 0
                                            ? Colors.green
                                            : Colors.red,
                                        fontSize: 9,
                                      ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _MiniSparkPainter(
                            vals: vals,
                            color: color,
                            progress: _anim.value,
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

class _MiniSparkPainter extends CustomPainter {
  final List<double> vals;
  final Color color;
  final double progress;
  _MiniSparkPainter({
    required this.vals,
    required this.color,
    required this.progress,
  });

  @override
  bool shouldRepaint(covariant _MiniSparkPainter o) =>
      o.progress != progress || o.vals != vals;

  @override
  void paint(Canvas canvas, Size size) {
    if (vals.length < 2) return;
    const pad = 4.0;
    final w = size.width - pad * 2, h = size.height - pad * 2;
    final minV = vals.reduce(math.min), maxV = vals.reduce(math.max);
    final range = (maxV - minV).clamp(1e-9, 1e18);
    final n = vals.length;
    final pts = List.generate(
      n,
      (i) => Offset(
        pad + i / (n - 1) * w,
        pad + h * (1 - (vals[i] - minV) / range * progress),
      ),
    );

    final path = _smoothPath(pts);
    final areaPath = Path.from(path)
      ..lineTo(pts.last.dx, pad + h)
      ..lineTo(pts.first.dx, pad + h)
      ..close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..color = color.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..isAntiAlias = true,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// 8. INTRADAY LINE WITH BREAKS
// ═══════════════════════════════════════════════════════════════════════════
