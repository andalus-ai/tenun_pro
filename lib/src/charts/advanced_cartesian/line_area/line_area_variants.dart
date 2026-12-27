library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_processor.dart';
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

part 'line_area_variants/area_pieces_chart.dart';
part 'line_area_variants/dynamic_time_series_chart.dart';
part 'line_area_variants/function_plot_chart.dart';
part 'line_area_variants/intraday_line_chart.dart';
part 'line_area_variants/line_click_add_chart.dart';
part 'line_area_variants/line_confidence_band_chart.dart';
part 'line_area_variants/line_gradient_chart.dart';
part 'line_area_variants/line_markline_chart.dart';
part 'line_area_variants/log_axis_chart.dart';
part 'line_area_variants/sparkline_matrix_chart.dart';

Path _smoothPath(List<Offset> pts, {double tension = 0.4}) {
  if (pts.isEmpty) return Path();
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (int i = 0; i < pts.length - 1; i++) {
    final p0 = pts[i], p1 = pts[i + 1];
    final cp = (p1.dx - p0.dx) * tension;
    p.cubicTo(p0.dx + cp, p0.dy, p1.dx - cp, p1.dy, p1.dx, p1.dy);
  }
  return p;
}

void _drawYGrid(
  Canvas canvas,
  ChartViewport vp,
  List<double> ticks,
  ChartPainterBase p,
  String Function(double) fmt,
) {
  for (final t in ticks) {
    final y = vp.toCanvasY(t);
    if (y < vp.top || y > vp.bottom) continue;
    canvas.drawLine(
      Offset(vp.left, y),
      Offset(vp.right, y),
      paintCache.stroke(p.theme.gridColor, 0.5),
    );
    final tp = textPainterCache.get(
      fmt(t),
      p.theme.typography.axisLabelStyle.copyWith(
        color: p.theme.axisLabelColor,
        fontSize: 9,
      ),
      align: TextAlign.right,
      maxWidth: 44,
    );
    tp.paint(canvas, Offset(vp.left - tp.width - 4, y - tp.height / 2));
  }
}

Map<String, dynamic> _lineVariantBaseJson(BaseChartConfig config) => {
  'type': chartTypeToString(config.type),
  if (config.title != null) 'title': config.title!.toJson(),
  if (config.tooltip != null) 'tooltip': config.tooltip!.toJson(),
  if (config.legend != null) 'legend': config.legend!.toJson(),
  if (config.toolbox != null) 'toolbox': config.toolbox!.toJson(),
  if (config.grid != null) 'grid': config.grid!.toJson(),
  if (config.series.isNotEmpty)
    'series': config.series.map((series) => series.toJson()).toList(),
};

double _readDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}
