import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'tenun_pro_catalog.dart';
import 'tenun_pro_entitlement.dart';
import 'registry/advanced_cartesian.dart' as advanced_cartesian_registry;
import 'registry/advanced_pie_radial.dart' as advanced_pie_radial_registry;
import 'registry/business_ai_ml.dart' as business_registry;
import 'registry/enterprise_analytics.dart' as enterprise_registry;
import 'registry/financial.dart' as financial_registry;
import 'registry/hierarchy_flow_graph.dart' as hierarchy_registry;

export 'tenun_pro_entitlement.dart';

enum TenunProImplementationPackage { tenun, tenunPro }

extension TenunProImplementationPackageInfo on TenunProImplementationPackage {
  String get packageName {
    return switch (this) {
      TenunProImplementationPackage.tenun => 'tenun',
      TenunProImplementationPackage.tenunPro => 'tenun_pro',
    };
  }

  bool get isProPackage => this == TenunProImplementationPackage.tenunPro;
}

/// Describes one licensed Tenun Pro catalog section and its migration metadata.
class TenunProManifestSection {
  const TenunProManifestSection({
    required this.catalogSection,
    required this.entitlement,
    required this.bundleName,
    required this.publicEntrypoint,
    required this.sourcePaths,
    required this.targetPaths,
    required this.migrationPhase,
    this.registrationsOverride,
    this.migratedImplementationPaths = const [],
    this.migratedSourcePaths = const [],
    this.sharedCoreDependencyPaths = const [],
    this.currentImplementationPackage = TenunProImplementationPackage.tenun,
    this.targetImplementationPackage = TenunProImplementationPackage.tenunPro,
    this.currentPublicApiPackage = TenunProImplementationPackage.tenun,
    this.targetPublicApiPackage = TenunProImplementationPackage.tenunPro,
    this.currentRegistrationPackage = TenunProImplementationPackage.tenun,
    this.targetRegistrationPackage = TenunProImplementationPackage.tenunPro,
    this.publicApiAdapterPath,
  });

  final TenunProCatalogSection catalogSection;
  final TenunProEntitlement entitlement;
  final String bundleName;
  final String publicEntrypoint;
  final TenunProImplementationPackage currentImplementationPackage;
  final TenunProImplementationPackage targetImplementationPackage;
  final TenunProImplementationPackage currentPublicApiPackage;
  final TenunProImplementationPackage targetPublicApiPackage;
  final TenunProImplementationPackage currentRegistrationPackage;
  final TenunProImplementationPackage targetRegistrationPackage;
  final List<String> sourcePaths;
  final List<String> targetPaths;
  final List<String> migratedImplementationPaths;
  final List<String> migratedSourcePaths;
  final List<String> sharedCoreDependencyPaths;
  final int migrationPhase;
  final List<ChartRegistration>? registrationsOverride;
  final String? publicApiAdapterPath;

  String get id => catalogSection.id;

  String get label => catalogSection.label;

  String get description => catalogSection.description;

  String get publicEntrypointPath => _publicEntrypointPath(publicEntrypoint);

  bool get usesUmbrellaEntrypoint {
    return publicEntrypoint.trim() == _tenunProUmbrellaEntrypoint;
  }

  List<ChartRegistration> get registrations {
    final override = registrationsOverride;
    if (override != null) {
      return List.unmodifiable(override);
    }

    return catalogSection.registrationList;
  }

  Set<ChartType> get chartTypes => catalogSection.chartTypes;

  bool get isPhysicallyInPro => currentImplementationPackage.isProPackage;

  bool get needsSourceMigration => !isPhysicallyInPro;

  List<String> get currentSourcePaths {
    if (isPhysicallyInPro) {
      return List.unmodifiable(targetPaths);
    }

    return List.unmodifiable(sourcePaths);
  }

  bool get hasPartialImplementationMigration {
    return needsSourceMigration && migratedImplementationPaths.isNotEmpty;
  }

  List<String> get pendingSourcePaths {
    if (!needsSourceMigration) {
      return const <String>[];
    }

    final migrated = migratedSourcePaths.toSet();
    return _uniqueStrings([
      for (final path in sourcePaths)
        if (!migrated.contains(path)) path,
    ]);
  }

  bool get isPublicApiInPro => currentPublicApiPackage.isProPackage;

  bool get needsPublicApiMigration => !isPublicApiInPro;

  bool get isRegistrationInPro => currentRegistrationPackage.isProPackage;

  bool get needsRegistrationMigration => !isRegistrationInPro;

  TenunProSectionMigrationProgress get migrationProgress {
    return TenunProSectionMigrationProgress(section: this);
  }

  RegistrationBundle get bundle {
    return RegistrationBundle(
      name: bundleName,
      description: description,
      registrations: registrations,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'entitlement': entitlement.name,
    'bundleName': bundleName,
    'publicEntrypoint': publicEntrypoint,
    'publicEntrypointPath': publicEntrypointPath,
    'usesUmbrellaEntrypoint': usesUmbrellaEntrypoint,
    'currentImplementationPackage': currentImplementationPackage.packageName,
    'targetImplementationPackage': targetImplementationPackage.packageName,
    'currentPublicApiPackage': currentPublicApiPackage.packageName,
    'targetPublicApiPackage': targetPublicApiPackage.packageName,
    'currentRegistrationPackage': currentRegistrationPackage.packageName,
    'targetRegistrationPackage': targetRegistrationPackage.packageName,
    if (publicApiAdapterPath != null)
      'publicApiAdapterPath': publicApiAdapterPath,
    'sourcePaths': List<String>.from(sourcePaths),
    'currentSourcePaths': List<String>.from(currentSourcePaths),
    'targetPaths': List<String>.from(targetPaths),
    if (migratedImplementationPaths.isNotEmpty)
      'migratedImplementationPaths': List<String>.from(
        migratedImplementationPaths,
      ),
    if (migratedSourcePaths.isNotEmpty)
      'migratedSourcePaths': List<String>.from(migratedSourcePaths),
    'pendingSourcePaths': pendingSourcePaths,
    if (sharedCoreDependencyPaths.isNotEmpty)
      'sharedCoreDependencyPaths': List<String>.from(sharedCoreDependencyPaths),
    'migrationPhase': migrationPhase,
    'migrationProgress': migrationProgress.toJson(),
    'needsSourceMigration': needsSourceMigration,
    'hasPartialImplementationMigration': hasPartialImplementationMigration,
    'needsPublicApiMigration': needsPublicApiMigration,
    'needsRegistrationMigration': needsRegistrationMigration,
    'chartTypes': [for (final type in chartTypes) chartTypeToString(type)],
  };
}

const _tenunProUmbrellaEntrypoint = 'package:tenun_pro/tenun_pro.dart';

String _publicEntrypointPath(String publicEntrypoint) {
  const packagePrefix = 'package:tenun_pro/';
  final uri = publicEntrypoint.trim();
  if (!uri.startsWith(packagePrefix) || !uri.endsWith('.dart')) {
    return '';
  }

  return 'tenun_pro/lib/${uri.substring(packagePrefix.length)}';
}

class TenunProSectionMigrationProgress {
  const TenunProSectionMigrationProgress({required this.section});

  final TenunProManifestSection section;

  bool get publicApiDone => section.isPublicApiInPro;

  bool get registrationDone => section.isRegistrationInPro;

  bool get implementationDone => section.isPhysicallyInPro;

  bool get implementationPartiallyDone {
    return section.hasPartialImplementationMigration;
  }

  int get completedStepCount {
    return [
      publicApiDone,
      registrationDone,
      implementationDone,
    ].where((done) => done).length;
  }

  int get totalStepCount => 3;

  double get fractionComplete => completedStepCount / totalStepCount;

  bool get isComplete => completedStepCount == totalStepCount;

  String get summary {
    return '$completedStepCount/$totalStepCount migration layers complete';
  }

  Map<String, dynamic> toJson() => {
    'publicApiDone': publicApiDone,
    'registrationDone': registrationDone,
    'implementationDone': implementationDone,
    'implementationPartiallyDone': implementationPartiallyDone,
    'migratedImplementationPathCount':
        section.migratedImplementationPaths.length,
    'migratedSourcePathCount': section.migratedSourcePaths.length,
    'pendingSourcePathCount': section.pendingSourcePaths.length,
    'completedStepCount': completedStepCount,
    'totalStepCount': totalStepCount,
    'fractionComplete': fractionComplete,
    'isComplete': isComplete,
    'summary': summary,
  };
}

class TenunProSourceSplitAudit {
  const TenunProSourceSplitAudit({required this.manifest});

  final TenunProPackageManifest manifest;

  List<TenunProManifestSection> get pendingSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (section.needsSourceMigration) section,
    ]);
  }

  List<TenunProManifestSection> get migratedSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (!section.needsSourceMigration) section,
    ]);
  }

  bool get isFullyMigrated => pendingSections.isEmpty;

  List<TenunProManifestSection> get partiallyMigratedSections {
    return List.unmodifiable([
      for (final section in pendingSections)
        if (section.hasPartialImplementationMigration) section,
    ]);
  }

  List<TenunProManifestSection> get pendingPublicApiSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (section.needsPublicApiMigration) section,
    ]);
  }

  List<TenunProManifestSection> get migratedPublicApiSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (!section.needsPublicApiMigration) section,
    ]);
  }

  bool get isPublicApiFullyMigrated => pendingPublicApiSections.isEmpty;

  List<TenunProManifestSection> get pendingRegistrationSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (section.needsRegistrationMigration) section,
    ]);
  }

  List<TenunProManifestSection> get migratedRegistrationSections {
    return List.unmodifiable([
      for (final section in manifest.sections)
        if (!section.needsRegistrationMigration) section,
    ]);
  }

  bool get isRegistrationFullyMigrated => pendingRegistrationSections.isEmpty;

  Set<ChartType> get pendingChartTypes {
    return {
      for (final section in pendingSections)
        for (final type in section.chartTypes) canonicalChartType(type),
    };
  }

  int get pendingChartTypeCount => pendingChartTypes.length;

  Map<String, TenunProSectionMigrationProgress> get sectionProgress {
    return Map.unmodifiable({
      for (final section in manifest.sections)
        section.id: section.migrationProgress,
    });
  }

  double get averageProgress {
    if (manifest.sections.isEmpty) {
      return 1;
    }

    final total = manifest.sections.fold<double>(
      0,
      (sum, section) => sum + section.migrationProgress.fractionComplete,
    );
    return total / manifest.sections.length;
  }

  List<TenunProSourceMigrationBatch> get migrationBatches {
    final byPhase = <int, List<TenunProManifestSection>>{};

    for (final section in pendingSections) {
      if (section.pendingSourcePaths.isEmpty) {
        continue;
      }
      byPhase.putIfAbsent(section.migrationPhase, () => []).add(section);
    }

    final phases = byPhase.keys.toList()..sort();
    return List.unmodifiable([
      for (final phase in phases)
        TenunProSourceMigrationBatch(
          phase: phase,
          sections: List.unmodifiable(byPhase[phase]!),
        ),
    ]);
  }

  TenunProSourceMigrationBatch? get nextBatch {
    final batches = migrationBatches;
    if (batches.isEmpty) {
      return null;
    }

    return batches.first;
  }

  TenunProManifestSection? get nextSection {
    return nextBatch?.sections.first;
  }

  Map<String, dynamic> toJson() => {
    'isFullyMigrated': isFullyMigrated,
    'pendingSectionIds': [for (final section in pendingSections) section.id],
    'migratedSectionIds': [for (final section in migratedSections) section.id],
    'partiallyMigratedSectionIds': [
      for (final section in partiallyMigratedSections) section.id,
    ],
    'pendingPublicApiSectionIds': [
      for (final section in pendingPublicApiSections) section.id,
    ],
    'migratedPublicApiSectionIds': [
      for (final section in migratedPublicApiSections) section.id,
    ],
    'pendingRegistrationSectionIds': [
      for (final section in pendingRegistrationSections) section.id,
    ],
    'migratedRegistrationSectionIds': [
      for (final section in migratedRegistrationSections) section.id,
    ],
    'nextSectionId': nextSection?.id,
    'averageProgress': averageProgress,
    'sectionProgress': {
      for (final entry in sectionProgress.entries)
        entry.key: entry.value.toJson(),
    },
    'migrationBatches': [for (final batch in migrationBatches) batch.toJson()],
    'sharedCoreDependencyPaths': _uniqueStrings([
      for (final section in manifest.sections)
        ...section.sharedCoreDependencyPaths,
    ]),
    'pendingChartTypeCount': pendingChartTypeCount,
    'pendingChartTypes': [
      for (final type in pendingChartTypes) chartTypeToString(type),
    ],
  };
}

class TenunProSourceMigrationBatch {
  const TenunProSourceMigrationBatch({
    required this.phase,
    required this.sections,
  });

  final int phase;
  final List<TenunProManifestSection> sections;

  List<String> get sectionIds {
    return List.unmodifiable([for (final section in sections) section.id]);
  }

  List<String> get sectionLabels {
    return List.unmodifiable([for (final section in sections) section.label]);
  }

  Set<ChartType> get chartTypes {
    return {
      for (final section in sections)
        for (final type in section.chartTypes) canonicalChartType(type),
    };
  }

  List<String> get sourcePaths {
    return _uniqueStrings([
      for (final section in sections) ...section.sourcePaths,
    ]);
  }

  List<String> get migratedSourcePaths {
    return _uniqueStrings([
      for (final section in sections) ...section.migratedSourcePaths,
    ]);
  }

  List<String> get pendingSourcePaths {
    return _uniqueStrings([
      for (final section in sections) ...section.pendingSourcePaths,
    ]);
  }

  List<String> get targetPaths {
    return _uniqueStrings([
      for (final section in sections) ...section.targetPaths,
    ]);
  }

  List<String> get sharedCoreDependencyPaths {
    return _uniqueStrings([
      for (final section in sections) ...section.sharedCoreDependencyPaths,
    ]);
  }

  Map<String, dynamic> toJson() => {
    'phase': phase,
    'sectionIds': sectionIds,
    'sectionLabels': sectionLabels,
    'sourcePaths': sourcePaths,
    'migratedSourcePaths': migratedSourcePaths,
    'pendingSourcePaths': pendingSourcePaths,
    'targetPaths': targetPaths,
    'sharedCoreDependencyPaths': sharedCoreDependencyPaths,
    'chartTypes': [for (final type in chartTypes) chartTypeToString(type)],
  };
}

List<String> _uniqueStrings(Iterable<String> values) {
  final seen = <String>{};
  final out = <String>[];

  for (final value in values) {
    if (seen.add(value)) {
      out.add(value);
    }
  }

  return List.unmodifiable(out);
}

class TenunProPackageManifest {
  const TenunProPackageManifest({required this.sections});

  final List<TenunProManifestSection> sections;

  Set<TenunProEntitlement> get entitlements {
    return {for (final section in sections) section.entitlement};
  }

  Set<String> get sectionIds {
    return {for (final section in sections) section.id};
  }

  List<ChartRegistration> get registrations {
    final seen = <ChartType>{};
    final registrations = <ChartRegistration>[];

    for (final section in sections) {
      for (final registration in section.registrations) {
        final type = canonicalChartType(registration.type);
        if (seen.add(type)) {
          registrations.add(registration);
        }
      }
    }

    return List.unmodifiable(registrations);
  }

  Set<ChartType> get chartTypes {
    return {
      for (final registration in registrations)
        canonicalChartType(registration.type),
    };
  }

  List<RegistrationBundle> get sectionBundles {
    return List.unmodifiable([for (final section in sections) section.bundle]);
  }

  TenunProManifestSection sectionForEntitlement(
    TenunProEntitlement entitlement,
  ) {
    for (final section in sections) {
      if (section.entitlement == entitlement) {
        return section;
      }
    }

    throw ArgumentError.value(
      entitlement,
      'entitlement',
      'Unknown Tenun Pro entitlement.',
    );
  }

  TenunProManifestSection sectionForId(String id) {
    for (final section in sections) {
      if (section.id == id) {
        return section;
      }
    }

    throw ArgumentError.value(id, 'id', 'Unknown Tenun Pro section id.');
  }

  TenunProManifestSection? sectionForType(ChartType type) {
    final canonicalType = canonicalChartType(type);

    for (final section in sections) {
      if (section.chartTypes.contains(canonicalType)) {
        return section;
      }
    }

    return null;
  }

  Map<String, dynamic> toJson() => {
    'sections': [for (final section in sections) section.toJson()],
    'sectionIds': List<String>.from(sectionIds),
    'entitlements': [for (final entitlement in entitlements) entitlement.name],
    'chartTypes': [for (final type in chartTypes) chartTypeToString(type)],
  };
}

final tenunProPackageManifest = TenunProPackageManifest(
  sections: [
    TenunProManifestSection(
      catalogSection: tenunProAdvancedCartesianCatalogSection,
      entitlement: TenunProEntitlement.advancedCartesian,
      bundleName: 'tenun_pro_advanced_cartesian',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_advanced_cartesian.dart',
      registrationsOverride: advanced_cartesian_registry
          .tenunProAdvancedCartesianChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath: 'tenun_pro/lib/src/charts/advanced_cartesian.dart',
      sourcePaths: [
        'tenun/lib/charts/bubble',
        'tenun/lib/charts/bar/bar_chart_variants.dart',
        'tenun/lib/charts/bar/rainfall_chart.dart',
        'tenun/lib/charts/line/line_area_variants.dart',
        'tenun/lib/charts/line/multi_x_axes_chart.dart',
        'tenun/lib/charts/line/line_style_item_chart.dart',
        'tenun/lib/charts/slope/slope_dumbbell_areabump_charts.dart',
        'tenun/lib/charts/combo',
        'tenun/lib/charts/histogram',
        'tenun/lib/charts/lollipop',
        'tenun/lib/charts/rigeline',
        'tenun/lib/charts/strip',
        'tenun/lib/charts/error_bar',
        'tenun/lib/charts/area/large_scale_area_chart.dart',
        'tenun/lib/charts/area/area_time_axis_chart.dart',
        'tenun/lib/registry/bundle_cartesian.dart',
      ],
      migratedSourcePaths: [
        'tenun/lib/charts/bubble',
        'tenun/lib/charts/bar/bar_chart_variants.dart',
        'tenun/lib/charts/bar/rainfall_chart.dart',
        'tenun/lib/charts/line/line_area_variants.dart',
        'tenun/lib/charts/line/multi_x_axes_chart.dart',
        'tenun/lib/charts/line/line_style_item_chart.dart',
        'tenun/lib/charts/slope/slope_dumbbell_areabump_charts.dart',
        'tenun/lib/charts/combo',
        'tenun/lib/charts/histogram',
        'tenun/lib/charts/lollipop',
        'tenun/lib/charts/rigeline',
        'tenun/lib/charts/strip',
        'tenun/lib/charts/error_bar',
        'tenun/lib/charts/area/large_scale_area_chart.dart',
        'tenun/lib/charts/area/area_time_axis_chart.dart',
        'tenun/lib/registry/bundle_cartesian.dart',
      ],
      sharedCoreDependencyPaths: ['tenun/lib/charts/scatter'],
      targetPaths: [
        'tenun_pro/lib/src/charts/advanced_cartesian.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_background_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_brush_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_gradient_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_label_rotation_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_normalized_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_race_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_rounded_stacked_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/negative_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/rainfall_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_config.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/simple_bubble_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/simple_packed_bubble_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo/combo_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/area_bump_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/dumbbell_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/slope_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/area_time_axis_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/large_scale_area_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/area_pieces_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/dynamic_time_series_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/function_plot_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/intraday_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_click_add_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_confidence_band_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_gradient_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_markline_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/log_axis_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/sparkline_matrix_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_style_item_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/multi_x_axes_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/error_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/histogram_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/lollipop_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/ridgeline_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/strip_chart.dart',
        'tenun_pro/lib/src/registry/advanced_cartesian.dart',
      ],
      migratedImplementationPaths: [
        'tenun_pro/lib/src/charts/advanced_cartesian/bar.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_background_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_brush_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_gradient_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_label_rotation_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_normalized_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_race_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_rounded_stacked_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/negative_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bar/rainfall_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/area_bump_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/dumbbell_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/comparison/slope_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo',
        'tenun_pro/lib/src/charts/advanced_cartesian/combo/combo_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/area_time_axis_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/large_scale_area_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/area_pieces_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/dynamic_time_series_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/function_plot_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/intraday_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_click_add_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_confidence_band_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_gradient_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_markline_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/log_axis_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/sparkline_matrix_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_style_item_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/multi_x_axes_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/error_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/histogram_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/lollipop_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/ridgeline_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/statistical/strip_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_config.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/simple_bubble_chart.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/bubble/simple_packed_bubble_chart.dart',
      ],
      migrationPhase: 2,
    ),
    TenunProManifestSection(
      catalogSection: tenunProAdvancedPieRadialCatalogSection,
      entitlement: TenunProEntitlement.advancedPieRadial,
      bundleName: 'tenun_pro_advanced_pie_radial',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_advanced_pie_radial.dart',
      registrationsOverride: advanced_pie_radial_registry
          .tenunProAdvancedPieRadialChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath: 'tenun_pro/lib/src/charts/advanced_pie_radial.dart',
      sourcePaths: [
        'tenun/lib/charts/pie',
        'tenun/lib/charts/radial',
        'tenun/lib/charts/radar',
        'tenun/lib/charts/gauge',
        'tenun/lib/charts/bullet',
        'tenun/lib/charts/polar_bar',
        'tenun/lib/charts/polar_line',
        'tenun/lib/charts/network',
        'tenun/lib/charts/bar/bar_chart_variants.dart',
        'tenun/lib/registry/bundle_pie.dart',
        'tenun/lib/registry/bundle_radial.dart',
      ],
      migratedSourcePaths: [
        'tenun/lib/charts/pie',
        'tenun/lib/charts/radial',
        'tenun/lib/charts/radar',
        'tenun/lib/charts/gauge',
        'tenun/lib/charts/bullet',
        'tenun/lib/charts/polar_bar',
        'tenun/lib/charts/polar_line',
        'tenun/lib/charts/network',
        'tenun/lib/charts/bar/bar_chart_variants.dart',
        'tenun/lib/registry/bundle_pie.dart',
        'tenun/lib/registry/bundle_radial.dart',
      ],
      sharedCoreDependencyPaths: ['tenun/lib/charts/bar/simple_bar_chart.dart'],
      targetPaths: [
        'tenun_pro/lib/src/charts/advanced_pie_radial.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/customized_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/calendar_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/donut_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/half_donut_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/nested_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/nightingale_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/padded_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/partition_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/pie_label_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/shared.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_label_align_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_special_label_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/bullet_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/gauge_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_line_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/radar_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_bullet_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_gauge_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radial_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radial_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/tangential_polar_bar_chart.dart',
        'tenun_pro/lib/src/registry/advanced_pie_radial.dart',
      ],
      migratedImplementationPaths: [
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/customized_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/calendar_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/donut_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/half_donut_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/nested_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/nightingale_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/padded_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/partition_pie_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/pie_label_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants/shared.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_label_align_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_special_label_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/bullet_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/gauge_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_line_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/polar_line_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/radar_config.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_bullet_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_gauge_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radial_bar_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radial_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/tangential_polar_bar_chart.dart',
        'tenun_pro/lib/src/registry/advanced_pie_radial.dart',
      ],
      migrationPhase: 3,
    ),
    TenunProManifestSection(
      catalogSection: tenunProFinancialCatalogSection,
      entitlement: TenunProEntitlement.financial,
      bundleName: 'tenun_pro_financial',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_financial.dart',
      registrationsOverride:
          financial_registry.tenunProFinancialChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath: 'tenun_pro/lib/src/charts/financial.dart',
      sourcePaths: [
        'tenun_pro/lib/src/charts/financial',
        'tenun_pro/lib/src/charts/financial/candlestick.dart',
        'tenun_pro/lib/src/charts/financial/candlestick_data.dart',
        'tenun_pro/lib/src/charts/financial/candlestick_ohlc_chart.dart',
        'tenun_pro/lib/src/charts/financial/financial_json.dart',
        'tenun_pro/lib/src/charts/financial/simple_candlestick_chart.dart',
        'tenun_pro/lib/src/charts/financial/trading.dart',
        'tenun_pro/lib/src/charts/financial/trading_charts.dart',
        'tenun_pro/lib/src/registry/financial.dart',
      ],
      targetPaths: [
        'tenun_pro/lib/src/charts/financial.dart',
        'tenun_pro/lib/src/charts/financial',
        'tenun_pro/lib/src/charts/financial/candlestick.dart',
        'tenun_pro/lib/src/charts/financial/candlestick_data.dart',
        'tenun_pro/lib/src/charts/financial/candlestick_ohlc_chart.dart',
        'tenun_pro/lib/src/charts/financial/financial_json.dart',
        'tenun_pro/lib/src/charts/financial/simple_candlestick_chart.dart',
        'tenun_pro/lib/src/charts/financial/trading.dart',
        'tenun_pro/lib/src/charts/financial/trading_charts.dart',
        'tenun_pro/lib/src/registry/financial.dart',
      ],
      migrationPhase: 1,
    ),
    TenunProManifestSection(
      catalogSection: tenunProEnterpriseAnalyticsCatalogSection,
      entitlement: TenunProEntitlement.enterpriseAnalytics,
      bundleName: 'tenun_pro_enterprise_analytics',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_enterprise_analytics.dart',
      registrationsOverride:
          enterprise_registry.tenunProEnterpriseAnalyticsChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath:
          'tenun_pro/lib/src/charts/enterprise_analytics.dart',
      sourcePaths: [
        'tenun/lib/charts/heatmap',
        'tenun/lib/charts/calendar',
        'tenun/lib/charts/box_plot',
        'tenun/lib/charts/boxen',
        'tenun/lib/charts/violin',
        'tenun/lib/charts/contour',
        'tenun/lib/charts/correlation',
        'tenun/lib/charts/matrix',
        'tenun/lib/charts/line/line_area_variants.dart',
        'tenun/lib/charts/parallel',
        'tenun/lib/charts/pararel',
        'tenun/lib/charts/sparkline',
        'tenun/lib/charts/custom',
        'tenun/lib/charts/choroplet',
        'tenun/lib/charts/network',
        'tenun/lib/charts/wordcloud',
        'tenun/lib/registry/bundle_matrix.dart',
        'tenun/lib/registry/bundle_calendar.dart',
        'tenun/lib/registry/bundle_geo.dart',
        'tenun/lib/registry/bundle_common.dart',
      ],
      migratedSourcePaths: [
        'tenun/lib/charts/heatmap',
        'tenun/lib/charts/calendar',
        'tenun/lib/charts/box_plot',
        'tenun/lib/charts/boxen',
        'tenun/lib/charts/violin',
        'tenun/lib/charts/contour',
        'tenun/lib/charts/correlation',
        'tenun/lib/charts/matrix',
        'tenun/lib/charts/line/line_area_variants.dart',
        'tenun/lib/charts/parallel',
        'tenun/lib/charts/pararel',
        'tenun/lib/charts/sparkline',
        'tenun/lib/charts/custom',
        'tenun/lib/charts/choroplet',
        'tenun/lib/charts/network',
        'tenun/lib/charts/wordcloud',
        'tenun/lib/registry/bundle_matrix.dart',
        'tenun/lib/registry/bundle_calendar.dart',
        'tenun/lib/registry/bundle_geo.dart',
        'tenun/lib/registry/bundle_common.dart',
      ],
      targetPaths: [
        'tenun_pro/lib/src/charts/enterprise_analytics.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/sparkline_matrix_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/box_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/calendar_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/choropleth_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/custom_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/heatmap_calendar_parallel_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/parallel_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_box_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_boxen_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_bubble_matrix_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_calendar_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_contour_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_correlation_matrix_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_parallel_coordinates_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_violin_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_word_cloud_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/sparkline_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/violin_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/matrix_operational.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/statistical.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics',
        'tenun_pro/lib/src/registry/enterprise_analytics.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/calendar.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/common.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/geo.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/matrix.dart',
      ],
      migratedImplementationPaths: [
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants.dart',
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/sparkline_matrix_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/box_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/calendar_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/choropleth_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/custom_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/heatmap_calendar_parallel_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/parallel_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_box_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_boxen_plot_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_bubble_matrix_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_calendar_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_contour_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_correlation_matrix_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_parallel_coordinates_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_violin_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_word_cloud_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/sparkline_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/violin_chart.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics',
        'tenun_pro/lib/src/registry/enterprise_analytics.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/calendar.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/common.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/geo.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/matrix.dart',
      ],
      migrationPhase: 4,
    ),
    TenunProManifestSection(
      catalogSection: tenunProHierarchyFlowGraphCatalogSection,
      entitlement: TenunProEntitlement.hierarchyFlowGraph,
      bundleName: 'tenun_pro_hierarchy_flow_graph',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_hierarchy_flow.dart',
      registrationsOverride:
          hierarchy_registry.tenunProHierarchyFlowGraphChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath:
          'tenun_pro/lib/src/charts/hierarchy_flow_graph.dart',
      sourcePaths: [
        'tenun/lib/charts/treemap',
        'tenun/lib/charts/sunburst',
        'tenun/lib/charts/sankey',
        'tenun/lib/charts/funnel',
        'tenun/lib/charts/alluvial',
        'tenun/lib/charts/arc',
        'tenun/lib/charts/chord',
        'tenun/lib/charts/gantt',
        'tenun/lib/charts/icicle',
        'tenun/lib/charts/network',
        'tenun/lib/charts/tree',
        'tenun/lib/charts/waterfall',
        'tenun/lib/registry/bundle_hierarchical.dart',
        'tenun/lib/registry/bundle_flow.dart',
        'tenun/lib/registry/bundle_graph.dart',
      ],
      migratedSourcePaths: [
        'tenun/lib/charts/treemap',
        'tenun/lib/charts/sunburst',
        'tenun/lib/charts/icicle',
        'tenun/lib/charts/tree',
        'tenun/lib/charts/sankey',
        'tenun/lib/charts/funnel',
        'tenun/lib/charts/alluvial',
        'tenun/lib/charts/arc',
        'tenun/lib/charts/chord',
        'tenun/lib/charts/gantt',
        'tenun/lib/charts/waterfall',
        'tenun/lib/charts/network',
        'tenun/lib/registry/bundle_hierarchical.dart',
        'tenun/lib/registry/bundle_flow.dart',
        'tenun/lib/registry/bundle_graph.dart',
      ],
      targetPaths: [
        'tenun_pro/lib/src/charts/hierarchy_flow_graph.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/flow_json.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/funnel_config.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/gantt_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/sankey.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_alluvial_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_arc_diagram_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_chord_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_funnel_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_gantt_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_sankey_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_waterfall_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/waterfall_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/waterfall_config.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph/simple_network_graph_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_icicle_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_sunburst_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_tree_diagram_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_treemap_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/sunburst.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap_chart.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/flow.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/graph.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/hierarchy.dart',
      ],
      migratedImplementationPaths: [
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/flow_json.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/funnel_config.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/gantt_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/sankey.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_alluvial_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_arc_diagram_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_chord_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_funnel_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_gantt_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_sankey_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/simple_waterfall_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/waterfall_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow/waterfall_config.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph/simple_network_graph_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_icicle_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_sunburst_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_tree_diagram_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_treemap_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/sunburst.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap_chart.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/flow.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/graph.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/hierarchy.dart',
      ],
      migrationPhase: 5,
    ),
    TenunProManifestSection(
      catalogSection: tenunProBusinessAiMlCatalogSection,
      entitlement: TenunProEntitlement.businessAiMl,
      bundleName: 'tenun_pro_business_ai_ml',
      publicEntrypoint: 'package:tenun_pro/tenun_pro_business_ai_ml.dart',
      registrationsOverride:
          business_registry.tenunProBusinessAiMlChartRegistrations,
      currentImplementationPackage: TenunProImplementationPackage.tenunPro,
      currentPublicApiPackage: TenunProImplementationPackage.tenunPro,
      currentRegistrationPackage: TenunProImplementationPackage.tenunPro,
      publicApiAdapterPath: 'tenun_pro/lib/src/charts/business_ai_ml.dart',
      sourcePaths: [
        'tenun/lib/charts/ai_ml',
        'tenun/lib/charts/indicator',
        'tenun/lib/charts/pareto',
        'tenun/lib/charts/s_curve',
        'tenun/lib/registry/bundle_ai_ml.dart',
        'tenun/lib/registry/bundle_business.dart',
      ],
      migratedSourcePaths: [
        'tenun/lib/charts/ai_ml',
        'tenun/lib/charts/indicator',
        'tenun/lib/charts/pareto',
        'tenun/lib/charts/s_curve',
        'tenun/lib/registry/bundle_ai_ml.dart',
        'tenun/lib/registry/bundle_business.dart',
      ],
      sharedCoreDependencyPaths: ['tenun/lib/charts/bar/simple_bar_chart.dart'],
      targetPaths: [
        'tenun_pro/lib/src/charts/business_ai_ml.dart',
        'tenun_pro/lib/src/charts/business_ai_ml',
        'tenun_pro/lib/src/charts/business_ai_ml/business_ai_ml_json.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/confusion_matrix_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/confusion_matrix_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/indicator_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/pareto_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/pareto_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/simple_pareto_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/s_curve_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/s_curve_config.dart',
        'tenun_pro/lib/src/registry/business_ai_ml',
        'tenun_pro/lib/src/registry/business_ai_ml.dart',
        'tenun_pro/lib/src/registry/business_ai_ml/ai_ml.dart',
        'tenun_pro/lib/src/registry/business_ai_ml/business_metrics.dart',
      ],
      migratedImplementationPaths: [
        'tenun_pro/lib/src/charts/business_ai_ml.dart',
        'tenun_pro/lib/src/charts/business_ai_ml',
        'tenun_pro/lib/src/charts/business_ai_ml/business_ai_ml_json.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/confusion_matrix_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/confusion_matrix_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/indicator_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/pareto_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/pareto_config.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/simple_pareto_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/s_curve_chart.dart',
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/s_curve_config.dart',
        'tenun_pro/lib/src/registry/business_ai_ml',
        'tenun_pro/lib/src/registry/business_ai_ml.dart',
        'tenun_pro/lib/src/registry/business_ai_ml/ai_ml.dart',
        'tenun_pro/lib/src/registry/business_ai_ml/business_metrics.dart',
      ],
      migrationPhase: 6,
    ),
  ],
);

extension TenunProEntitlementInfo on TenunProEntitlement {
  TenunProManifestSection get manifestSection {
    return tenunProPackageManifest.sectionForEntitlement(this);
  }

  String get sectionId => manifestSection.id;

  String get label => manifestSection.label;
}

TenunProEntitlement tenunProEntitlementForSectionId(String sectionId) {
  return tenunProPackageManifest.sectionForId(sectionId).entitlement;
}

TenunProManifestSection? tenunProManifestSectionForType(ChartType type) {
  return tenunProPackageManifest.sectionForType(type);
}

TenunProSourceSplitAudit auditTenunProSourceSplit() {
  return TenunProSourceSplitAudit(manifest: tenunProPackageManifest);
}
