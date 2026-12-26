import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_signature.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/series.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

double _readDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

List<Series> _seriesFromJson(Object? value) => (value as List? ?? [])
    .whereType<Map>()
    .map((series) => Series.fromJson(Map<String, dynamic>.from(series)))
    .toList();

/// Polar bar chart where category labels are rotated tangentially (90°
/// offset from the radial direction) so they read along the arc.
///
/// JSON:
/// ```json
/// { "type": "tangentialPolarBar",
///   "categories": ["Jan","Feb","Mar","Apr","May","Jun"],
///   "series": [{ "data": [120,200,150,80,70,110] }] }
/// ```
class TangentialPolarBarConfig extends BaseChartConfig {
  final List<String> categories;
  final bool showValues;
  final double innerRadius;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  TangentialPolarBarConfig({
    required this.categories,
    required super.series,
    this.theme = ChartTheme.light,
    this.showValues = true,
    this.innerRadius = 0.3,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.tangentialPolarBar);

  @override
  Widget buildChart() => _TangentialPolarWidget(config: this);

  factory TangentialPolarBarConfig.fromJson(Map<String, dynamic> j) {
    final cats = (j['categories'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final s = _seriesFromJson(j['series']);
    return TangentialPolarBarConfig(
      categories: cats,
      series: s,
      showValues: j['showValues'] as bool? ?? true,
      innerRadius: _readDouble(j['innerRadius'], 0.3),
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
    'innerRadius': innerRadius,
  };
}

class _TangentialPolarWidget extends StatefulWidget {
  final TangentialPolarBarConfig config;
  const _TangentialPolarWidget({required this.config});
  @override
  State<_TangentialPolarWidget> createState() => _TangPolState();
}

class _TangPolState extends State<_TangentialPolarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  TangentialPolarBarConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _TangentialPolarWidget oldWidget) {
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
            painter: _TangPolPainter(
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

class _TangPolPainter extends ChartPainterBase {
  final TangentialPolarBarConfig cfg;
  final double progress;
  final String dataSignature;
  _TangPolPainter({
    required this.cfg,
    required this.progress,
    required this.dataSignature,
  }) : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _TangPolPainter o) =>
      o.progress != progress || o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cfg.categories.length;
    if (n == 0 || cfg.series.isEmpty) return;
    final cx = size.width / 2, cy = size.height / 2;
    final outerR = math.min(cx, cy) * 0.78;
    final innerR = outerR * cfg.innerRadius;
    const pad = 20.0;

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

    final sliceAngle = 2 * math.pi / n;
    final startOffset = -math.pi / 2;

    for (int i = 0; i < n; i++) {
      final val =
          cfg.series.first.data != null && i < cfg.series.first.data!.length
          ? (cfg.series.first.data![i] as num).toDouble()
          : 0.0;
      final color = theme.seriesColor(i, explicitColor: cfg.series.first.color);
      final barR = innerR + ((outerR - innerR - pad) * val / maxVal * progress);
      final startAngle = startOffset + i * sliceAngle + sliceAngle * 0.05;
      final sweepAngle = sliceAngle * 0.9;

      final path = Path()
        ..moveTo(
          cx + innerR * math.cos(startAngle),
          cy + innerR * math.sin(startAngle),
        )
        ..arcTo(
          Rect.fromCircle(center: Offset(cx, cy), radius: innerR),
          startAngle,
          sweepAngle,
          false,
        )
        ..lineTo(
          cx + barR * math.cos(startAngle + sweepAngle),
          cy + barR * math.sin(startAngle + sweepAngle),
        )
        ..arcTo(
          Rect.fromCircle(center: Offset(cx, cy), radius: barR),
          startAngle + sweepAngle,
          -sweepAngle,
          false,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      // Tangential label at outer edge, rotated 90° from radial
      final midAngle = startAngle + sweepAngle / 2;
      final labelR = barR + 14;
      final lx = cx + labelR * math.cos(midAngle);
      final ly = cy + labelR * math.sin(midAngle);
      final tp = textPainterCache.get(
        cfg.categories[i],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9.5,
        ),
      );
      canvas.save();
      canvas.translate(lx, ly);
      // tangential = radial + 90°
      double rot = midAngle + math.pi / 2;
      if (rot > math.pi / 2 && rot < 3 * math.pi / 2) rot += math.pi;
      canvas.rotate(rot);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }
}
