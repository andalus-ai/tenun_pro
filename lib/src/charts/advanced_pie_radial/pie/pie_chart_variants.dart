/// Pie chart variants — specialized pie/donut/rose chart types.
///
/// Charts in this library:
///   • [DonutChartConfig]         — standard donut with centre label
///   • [HalfDonutChartConfig]     — 180° semicircle donut
///   • [PaddedPieChartConfig]     — pie with configurable pad angle between slices
///   • [NightingaleChartConfig]   — rose / nightingale (polar bar arcs)
///   • [NestedPieChartConfig]     — concentric ring charts (multi-level)
///   • [PartitionPieChartConfig]  — one slice subdivided into sub-slices
///   • [CalendarPieChartConfig]   — mini-pie rendered per calendar day cell
///   • [PieLabelLineConfig]       — pie with configurable label-line adjust
///   • [PieSpecialLabelConfig]    — pie with custom per-slice label styling
library;

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

part 'pie_chart_variants/shared.dart';
part 'pie_chart_variants/donut_chart.dart';
part 'pie_chart_variants/half_donut_chart.dart';
part 'pie_chart_variants/padded_pie_chart.dart';
part 'pie_chart_variants/nightingale_chart.dart';
part 'pie_chart_variants/nested_pie_chart.dart';
part 'pie_chart_variants/partition_pie_chart.dart';
part 'pie_chart_variants/calendar_pie_chart.dart';
part 'pie_chart_variants/pie_label_line_chart.dart';
