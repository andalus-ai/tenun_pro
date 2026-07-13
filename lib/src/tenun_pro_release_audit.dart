import 'tenun_pro_manifest.dart';
import 'tenun_pro_manifest_validation.dart';
import 'tenun_pro_migration_readiness.dart';
import 'tenun_pro_distribution_readiness.dart';
import 'tenun_pro_license_readiness.dart';
import 'tenun_pro_tier.dart';

const Set<String> tenunProCommercialOnlyExportPaths = {
  'charts/area/area_time_axis_chart.dart',
  'charts/area/large_scale_area_chart.dart',
  'charts/area/simple_horizon_chart.dart',
  'charts/area/simple_streamgraph_chart.dart',
  'charts/bar/bar_chart_variants.dart',
  'charts/bar/rainfall_chart.dart',
  'charts/line/line_area_variants.dart',
  'charts/line/line_style_item_chart.dart',
  'charts/line/multi_x_axes_chart.dart',
  'charts/pie/customized_pie_chart.dart',
  'charts/pie/pie_chart_variants.dart',
  'charts/pie/pie_label_align_chart.dart',
  'charts/pie/pie_special_label_chart.dart',
  'registry/bundle_ai_ml.dart',
  'registry/bundle_business.dart',
  'registry/bundle_calendar.dart',
  'registry/bundle_cartesian.dart',
  'registry/bundle_common.dart',
  'registry/bundle_financial.dart',
  'registry/bundle_flow.dart',
  'registry/bundle_geo.dart',
  'registry/bundle_graph.dart',
  'registry/bundle_hierarchical.dart',
  'registry/bundle_matrix.dart',
  'registry/bundle_pie.dart',
  'registry/bundle_radial.dart',
};

const List<String> tenunProCommercialOnlyExportPrefixes = [
  'charts/ai_ml/',
  'charts/alluvial/',
  'charts/arc/',
  'charts/box_plot/',
  'charts/boxen/',
  'charts/bubble/',
  'charts/bullet/',
  'charts/calendar/',
  'charts/candle/',
  'charts/choroplet/',
  'charts/chord/',
  'charts/combo/',
  'charts/contour/',
  'charts/correlation/',
  'charts/error_bar/',
  'charts/gantt/',
  'charts/gauge/',
  'charts/heatmap/',
  'charts/histogram/',
  'charts/icicle/',
  'charts/indicator/',
  'charts/lollipop/',
  'charts/matrix/',
  'charts/network/',
  'charts/packed_bubble/',
  'charts/parallel/',
  'charts/pareto/',
  'charts/polar_bar/',
  'charts/polar_line/',
  'charts/radar/',
  'charts/radial/',
  'charts/rigeline/',
  'charts/s_curve/',
  'charts/sankey/',
  'charts/sparkline/',
  'charts/strip/',
  'charts/sunburst/',
  'charts/trading/',
  'charts/tree/',
  'charts/treemap/',
  'charts/violin/',
  'charts/waterfall/',
  'charts/wordcloud/',
];

const Set<String> tenunProAllowedSharedChartImportPaths = {
  'charts/bar/simple_bar_chart.dart',
  'charts/common/simple_chart_reference_line.dart',
  'charts/line/simple_line_chart.dart',
  'charts/scatter/simple_scatter_chart.dart',
};

class TenunProCorePublicApiLeak {
  const TenunProCorePublicApiLeak({required this.exportPath});

  final String exportPath;

  String get message {
    return 'Core public API exports commercial implementation "$exportPath".';
  }

  Map<String, dynamic> toJson() => {
    'exportPath': exportPath,
    'message': message,
  };
}

/// Reports a Pro entrypoint that still re-exports an implementation from the
/// legacy `package:tenun/charts/*` namespace.
class TenunProCompatibilityExportLeak {
  const TenunProCompatibilityExportLeak({required this.exportPath});

  final String exportPath;

  String get message {
    return 'Pro public API exports legacy Tenun chart implementation '
        '"$exportPath".';
  }

  Map<String, dynamic> toJson() => {
    'exportPath': exportPath,
    'message': message,
  };
}

/// Reports a Pro implementation that imports a commercial chart from the
/// legacy `package:tenun/charts/*` namespace instead of Pro-local source.
class TenunProCompatibilityImportLeak {
  const TenunProCompatibilityImportLeak({required this.importPath});

  final String importPath;

  String get message {
    return 'Pro implementation imports legacy Tenun chart dependency '
        '"$importPath".';
  }

  Map<String, dynamic> toJson() => {
    'importPath': importPath,
    'message': message,
  };
}

class TenunProReleaseReadinessAudit {
  const TenunProReleaseReadinessAudit({
    required this.packageBoundary,
    required this.distributionReadiness,
    required this.licenseReadiness,
    required this.migrationReadiness,
    required this.manifestValidation,
    required this.corePublicApiLeaks,
    required this.legacyPublicApiLeaks,
    required this.proCompatibilityExportLeaks,
    this.proCompatibilityImportLeaks = const [],
    this.sourceResidue = const TenunProSourceResidueReport(entries: []),
  });

  final TenunPackageBoundaryAudit packageBoundary;
  final TenunProDistributionReadinessReport distributionReadiness;
  final TenunProLicenseReadinessReport licenseReadiness;
  final TenunProSourceMigrationReadinessReport migrationReadiness;
  final TenunProManifestValidationReport manifestValidation;
  final List<TenunProCorePublicApiLeak> corePublicApiLeaks;
  final List<TenunProCorePublicApiLeak> legacyPublicApiLeaks;
  final List<TenunProCompatibilityExportLeak> proCompatibilityExportLeaks;
  final List<TenunProCompatibilityImportLeak> proCompatibilityImportLeaks;
  final TenunProSourceResidueReport sourceResidue;

  bool get isClean {
    return packageBoundary.isClean &&
        distributionReadiness.isReady &&
        licenseReadiness.isReady &&
        manifestValidation.isValid &&
        corePublicApiLeaks.isEmpty &&
        proCompatibilityExportLeaks.isEmpty &&
        proCompatibilityImportLeaks.isEmpty &&
        migrationReadiness.areAdaptersComplete;
  }

  bool get isReadyForImplementationMigration {
    return isClean && migrationReadiness.isImplementationReady;
  }

  bool get isImplementationMigrationComplete {
    return migrationReadiness.isComplete;
  }

  bool get isReadyForRelease {
    return isClean && isImplementationMigrationComplete;
  }

  bool get hasLegacyPublicApiLeaks {
    return legacyPublicApiLeaks.isNotEmpty;
  }

  bool get isReadyForStrictCorePackageRelease {
    return isReadyForRelease && !hasLegacyPublicApiLeaks;
  }

  List<String> get issues {
    return List.unmodifiable([
      ...packageBoundary.issues,
      ...distributionReadiness.issueMessages,
      ...licenseReadiness.issueMessages,
      for (final issue in manifestValidation.issues) issue.message,
      for (final leak in corePublicApiLeaks) leak.message,
      for (final leak in proCompatibilityExportLeaks) leak.message,
      for (final leak in proCompatibilityImportLeaks) leak.message,
      if (!migrationReadiness.areAdaptersComplete)
        'Pro public API and registration adapters are not complete.',
    ]);
  }

  List<String> get legacyIssues {
    return List.unmodifiable([
      for (final leak in legacyPublicApiLeaks)
        'Legacy compatibility API exports commercial implementation '
            '"${leak.exportPath}".',
    ]);
  }

  List<String> get strictReleaseIssues {
    return List.unmodifiable([...issues, ...legacyIssues]);
  }

  Map<String, dynamic> toJson() => {
    'isClean': isClean,
    'isReadyForImplementationMigration': isReadyForImplementationMigration,
    'isImplementationMigrationComplete': isImplementationMigrationComplete,
    'isReadyForRelease': isReadyForRelease,
    'hasLegacyPublicApiLeaks': hasLegacyPublicApiLeaks,
    'isReadyForStrictCorePackageRelease': isReadyForStrictCorePackageRelease,
    'issues': issues,
    'legacyIssues': legacyIssues,
    'strictReleaseIssues': strictReleaseIssues,
    'corePublicApiLeaks': [
      for (final leak in corePublicApiLeaks) leak.toJson(),
    ],
    'legacyPublicApiLeaks': [
      for (final leak in legacyPublicApiLeaks) leak.toJson(),
    ],
    'proCompatibilityExportLeaks': [
      for (final leak in proCompatibilityExportLeaks) leak.toJson(),
    ],
    'proCompatibilityImportLeaks': [
      for (final leak in proCompatibilityImportLeaks) leak.toJson(),
    ],
    'sourceResidue': sourceResidue.toJson(),
    'packageBoundary': packageBoundary.toJson(),
    'distributionReadiness': distributionReadiness.toJson(),
    'licenseReadiness': licenseReadiness.toJson(),
    'migrationReadiness': migrationReadiness.toJson(),
    'manifestValidation': manifestValidation.toJson(),
  };
}

TenunProReleaseReadinessAudit auditTenunProReleaseReadiness({
  Iterable<String> corePublicExportPaths = const <String>[],
  Iterable<String> legacyPublicExportPaths = const <String>[],
  Iterable<String> proPublicExportPaths = const <String>[],
  Iterable<String> proImplementationImportPaths = const <String>[],
  TenunProManifestPathExists? pathExists,
}) {
  return TenunProReleaseReadinessAudit(
    packageBoundary: auditTenunPackageBoundary(),
    distributionReadiness: auditTenunProDistributionReadiness(),
    licenseReadiness: auditTenunProLicenseReadiness(),
    migrationReadiness: auditTenunProMigrationReadiness(),
    manifestValidation: tenunProPackageManifest.validate(
      pathExists: pathExists,
    ),
    corePublicApiLeaks: _findCorePublicApiLeaks(corePublicExportPaths),
    legacyPublicApiLeaks: _findCorePublicApiLeaks(legacyPublicExportPaths),
    proCompatibilityExportLeaks: _findProCompatibilityExportLeaks(
      proPublicExportPaths,
    ),
    proCompatibilityImportLeaks: _findProCompatibilityImportLeaks(
      proImplementationImportPaths,
    ),
    sourceResidue: auditTenunProSourceResidue(
      pathExists: pathExists == null ? null : (path) => pathExists(path),
    ),
  );
}

List<TenunProCorePublicApiLeak> _findCorePublicApiLeaks(
  Iterable<String> corePublicExportPaths,
) {
  final leaks = <TenunProCorePublicApiLeak>[];

  for (final rawPath in corePublicExportPaths) {
    final path = _normalizeExportPath(rawPath);
    if (_isCommercialOnlyExport(path)) {
      leaks.add(TenunProCorePublicApiLeak(exportPath: path));
    }
  }

  return List.unmodifiable(leaks);
}

List<TenunProCompatibilityExportLeak> _findProCompatibilityExportLeaks(
  Iterable<String> proPublicExportPaths,
) {
  final leaks = <TenunProCompatibilityExportLeak>[];

  for (final rawPath in proPublicExportPaths) {
    if (_isLegacyTenunChartExport(rawPath)) {
      leaks.add(
        TenunProCompatibilityExportLeak(
          exportPath: _normalizeExportPath(rawPath),
        ),
      );
    }
  }

  return List.unmodifiable(leaks);
}

List<TenunProCompatibilityImportLeak> _findProCompatibilityImportLeaks(
  Iterable<String> proImplementationImportPaths,
) {
  final leaks = <TenunProCompatibilityImportLeak>[];

  for (final rawPath in proImplementationImportPaths) {
    final path = _normalizeExportPath(rawPath);
    if (_isLegacyTenunChartExport(rawPath) &&
        !tenunProAllowedSharedChartImportPaths.contains(path)) {
      leaks.add(TenunProCompatibilityImportLeak(importPath: path));
    }
  }

  return List.unmodifiable(leaks);
}

bool _isCommercialOnlyExport(String path) {
  if (tenunProCommercialOnlyExportPaths.contains(path)) {
    return true;
  }

  for (final prefix in tenunProCommercialOnlyExportPrefixes) {
    if (path.startsWith(prefix)) {
      return true;
    }
  }

  return false;
}

bool _isLegacyTenunChartExport(String path) {
  final out = path.trim();
  return out.startsWith('package:tenun/charts/') ||
      out.startsWith('tenun/lib/charts/');
}

String _normalizeExportPath(String path) {
  var out = path.trim();
  if (out.startsWith('package:tenun/')) {
    out = out.substring('package:tenun/'.length);
  }
  if (out.startsWith('tenun/lib/')) {
    out = out.substring('tenun/lib/'.length);
  }
  if (out.startsWith('lib/')) {
    out = out.substring('lib/'.length);
  }
  return out;
}
