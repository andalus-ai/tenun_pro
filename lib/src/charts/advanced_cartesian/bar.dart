library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_processor.dart';
import 'package:tenun_core/core/chart_data_signature.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_render_pipeline.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/series.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';
import 'package:tenun_core/tenun_core.dart' hide Series, TenunFontWeight;

part 'bar/bar_background_chart.dart';
part 'bar/bar_brush_chart.dart';
part 'bar/bar_gradient_chart.dart';
part 'bar/bar_label_rotation_chart.dart';
part 'bar/bar_normalized_chart.dart';
part 'bar/bar_race_chart.dart';
part 'bar/bar_rounded_stacked_chart.dart';
part 'bar/negative_bar_chart.dart';
part 'bar/rainfall_chart.dart';

double _readDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

List<Series> _seriesFromJson(Object? value) => (value as List? ?? [])
    .whereType<Map>()
    .map((series) => Series.fromJson(Map<String, dynamic>.from(series)))
    .toList();

void _drawRoundedTopRect(Canvas canvas, Rect rect, double radius, Paint paint) {
  if (radius <= 0 || rect.height <= 0) {
    canvas.drawRect(rect, paint);
    return;
  }
  final r = math.min(radius, rect.height / 2);
  final path = Path()
    ..moveTo(rect.left, rect.bottom)
    ..lineTo(rect.left, rect.top + r)
    ..arcToPoint(
      Offset(rect.left + r, rect.top),
      radius: Radius.circular(r),
      clockwise: false,
    )
    ..lineTo(rect.right - r, rect.top)
    ..arcToPoint(
      Offset(rect.right, rect.top + r),
      radius: Radius.circular(r),
      clockwise: false,
    )
    ..lineTo(rect.right, rect.bottom)
    ..close();
  canvas.drawPath(path, paint);
}
