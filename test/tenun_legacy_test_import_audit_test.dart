import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/tenun_legacy_test_import_audit.dart';

const int _legacyBarrelImportCeiling = 28;
const List<String> _migratedLegacyFiles = [
  'examples/main.dart',
  'test/core_config_parsing_test.dart',
  'test/simple_alluvial_chart_test.dart',
  'test/simple_arc_diagram_chart_test.dart',
  'test/simple_barcode_plot_chart_test.dart',
  'test/simple_beeswarm_chart_test.dart',
  'test/simple_binned_dot_plot_chart_test.dart',
  'test/simple_bland_altman_chart_test.dart',
  'test/simple_box_plot_chart_test.dart',
  'test/simple_boxen_plot_chart_test.dart',
  'test/simple_bump_chart_test.dart',
  'test/simple_bubble_chart_test.dart',
  'test/simple_bubble_matrix_chart_test.dart',
  'test/simple_bullet_chart_test.dart',
  'test/simple_calendar_heatmap_chart_test.dart',
  'test/simple_candlestick_chart_test.dart',
  'test/simple_chord_chart_test.dart',
  'test/simple_cohort_retention_chart_test.dart',
  'test/simple_continuous_heatmap_chart_test.dart',
  'test/simple_contour_chart_test.dart',
  'test/simple_control_chart_test.dart',
  'test/simple_correlation_matrix_chart_test.dart',
  'test/simple_cycle_plot_chart_test.dart',
  'test/simple_density_chart_test.dart',
  'test/simple_connected_scatter_chart_test.dart',
  'test/simple_dot_density_chart_test.dart',
  'test/simple_dot_plot_chart_test.dart',
  'test/simple_forest_plot_chart_test.dart',
  'test/simple_fan_chart_test.dart',
  'test/simple_frequency_polygon_chart_test.dart',
  'test/simple_funnel_chart_test.dart',
  'test/simple_gantt_chart_test.dart',
  'test/simple_gauge_chart_test.dart',
  'test/simple_horizon_chart_test.dart',
  'test/simple_icicle_chart_test.dart',
  'test/simple_hexbin_chart_test.dart',
  'test/simple_bar_chart_test.dart',
  'test/simple_donut_chart_test.dart',
  'test/simple_dumbbell_chart_test.dart',
  'test/simple_ecdf_chart_test.dart',
  'test/simple_error_bar_chart_test.dart',
  'test/simple_event_strip_chart_test.dart',
  'test/simple_heatmap_chart_test.dart',
  'test/simple_histogram_chart_test.dart',
  'test/simple_line_area_chart_test.dart',
  'test/simple_likert_chart_test.dart',
  'test/simple_lollipop_chart_test.dart',
  'test/simple_lorenz_curve_chart_test.dart',
  'test/simple_marimekko_chart_test.dart',
  'test/simple_milestone_chart_test.dart',
  'test/simple_mosaic_plot_chart_test.dart',
  'test/simple_network_graph_chart_test.dart',
  'test/simple_packed_bubble_chart_test.dart',
  'test/simple_parallel_coordinates_chart_test.dart',
  'test/simple_pareto_chart_test.dart',
  'test/simple_population_pyramid_chart_test.dart',
  'test/simple_pictogram_chart_test.dart',
  'test/simple_punch_card_chart_test.dart',
  'test/simple_qq_plot_chart_test.dart',
  'test/simple_quadrant_chart_test.dart',
  'test/simple_radar_chart_test.dart',
  'test/simple_range_chart_test.dart',
  'test/simple_radial_bar_chart_test.dart',
  'test/simple_radial_heatmap_chart_test.dart',
  'test/simple_raincloud_chart_test.dart',
  'test/simple_ridgeline_chart_test.dart',
  'test/simple_rose_chart_test.dart',
  'test/simple_rug_plot_chart_test.dart',
  'test/simple_sankey_chart_test.dart',
  'test/simple_scatter_chart_test.dart',
  'test/simple_scatter_plot_matrix_chart_test.dart',
  'test/simple_sina_plot_chart_test.dart',
  'test/simple_slope_chart_test.dart',
  'test/simple_small_multiples_chart_test.dart',
  'test/simple_spiral_chart_test.dart',
  'test/simple_step_chart_test.dart',
  'test/simple_strip_plot_chart_test.dart',
  'test/simple_streamgraph_chart_test.dart',
  'test/simple_sunburst_chart_test.dart',
  'test/simple_ternary_chart_test.dart',
  'test/simple_timeline_chart_test.dart',
  'test/simple_tile_map_chart_test.dart',
  'test/simple_tornado_chart_test.dart',
  'test/simple_tree_diagram_chart_test.dart',
  'test/simple_treemap_chart_test.dart',
  'test/simple_upset_chart_test.dart',
  'test/simple_venn_chart_test.dart',
  'test/simple_violin_chart_test.dart',
  'test/simple_voronoi_chart_test.dart',
  'test/simple_waffle_chart_test.dart',
  'test/simple_waterfall_chart_test.dart',
  'test/simple_word_cloud_chart_test.dart',
];

void main() {
  test(
    'legacy tenun test barrel imports only decrease from the migration baseline',
    () {
      final tenunPackageRoot = Directory(
        '${Directory.current.parent.path}/tenun',
      );
      expect(tenunPackageRoot.existsSync(), isTrue);

      final audit = auditTenunLegacyTestImports(
        tenunPackageRoot: tenunPackageRoot,
        migratedFiles: _migratedLegacyFiles,
      );

      expect(
        audit.legacyBarrelCount,
        lessThanOrEqualTo(_legacyBarrelImportCeiling),
        reason: audit.summary,
      );
      expect(
        audit.migratedFilesStillUsingLegacyBarrel,
        isEmpty,
        reason:
            'Already migrated files must keep using tenun_core/pro entrypoints.',
      );
      final legacyPaths = audit.legacyBarrelFiles.map(
        (file) => file.relativePath,
      );
      for (final migratedFile in _migratedLegacyFiles) {
        expect(legacyPaths, isNot(contains(migratedFile)));
      }
      expect(
        audit.toJson(),
        containsPair('legacyBarrelCount', audit.legacyBarrelCount),
      );
    },
  );
}
