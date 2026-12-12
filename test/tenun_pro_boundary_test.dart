import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_pro/tenun_pro_financial.dart' as financial;

void main() {
  test('package split manifest exposes chart ownership source of truth', () {
    final manifest = tenunPackageSplitManifest;

    expect(manifest.apacheCorePackageName, 'tenun');
    expect(manifest.commercialProPackageName, 'tenun_pro');
    expect(
      manifest.isClean,
      isTrue,
      reason: manifest.issues.map((issue) => issue.message).join('\n'),
    );
    expect(manifest.apacheCoreTypes, contains(ChartType.bar));
    expect(manifest.commercialProTypes, contains(ChartType.candlestick));
    expect(manifest.overlappingTypes, isEmpty);

    final bar = manifest.entryForType(ChartType.bar);
    final candlestick = manifest.entryForType(ChartType.candlestick);

    expect(bar, isNotNull);
    expect(bar!.role, TenunPackageSplitRole.apacheCore);
    expect(bar.packageName, 'tenun');
    expect(candlestick, isNotNull);
    expect(candlestick!.role, TenunPackageSplitRole.commercialPro);
    expect(candlestick.packageName, 'tenun_pro');
    expect(candlestick.catalogSectionId, 'financial');
    expect(
      manifest
          .entriesForRole(TenunPackageSplitRole.commercialPro)
          .map((entry) => entry.type),
      containsAll([ChartType.candlestick, ChartType.heatmap]),
    );

    final json = manifest.toJson();

    expect(json, containsPair('apacheCorePackage', 'tenun'));
    expect(json, containsPair('commercialProPackage', 'tenun_pro'));
    expect(json['commercialProSectionIds'], contains('financial'));
    final proSections = json['commercialProSections'] as List<dynamic>;
    final financialSection = proSections
        .cast<Map<String, dynamic>>()
        .firstWhere((section) => section['id'] == 'financial');
    expect(financialSection, containsPair('label', 'Financial'));
    expect(financialSection, containsPair('entitlement', 'financial'));
    expect(financialSection['chartTypes'], contains('candlestick'));
    expect(financialSection['chartCount'], greaterThan(0));
    final typedSummary = TenunPackageBoundaryManifestSummary.fromJson(json);
    expect(typedSummary.apacheCorePackage, 'tenun');
    expect(typedSummary.commercialProPackage, 'tenun_pro');
    expect(
      typedSummary.commercialProSections.map((section) => section.id),
      contains('financial'),
    );
    expect(
      typedSummary.toJson(),
      containsPair('commercialProPackage', 'tenun_pro'),
    );
    expect(json['issues'], isEmpty);
  });

  test('package boundary audit is clean', () {
    final audit = auditTenunPackageBoundary();

    expect(audit.isClean, isTrue, reason: audit.issues.join('\n'));
    expect(audit.overlappingTypes, isEmpty);
    expect(audit.coreTypes, contains(ChartType.bar));
    expect(audit.proTypes, contains(ChartType.candlestick));
    expect(audit.manifest?.apacheCorePackage, 'tenun');
    expect(audit.manifest?.commercialProPackage, 'tenun_pro');
    expect(audit.manifest?.commercialProSectionIds, contains('financial'));
    expect(
      audit.manifest?.commercialProSections.map((section) => section.id),
      contains('financial'),
    );
    expect(
      audit.toJson()['manifest'],
      containsPair('commercialProSectionIds', contains('financial')),
    );
    expect(
      audit.toJson()['manifest'],
      containsPair(
        'commercialProSections',
        contains(containsPair('id', 'financial')),
      ),
    );
  });

  test('release readiness audit keeps apache core public API clean', () {
    final audit = auditTenunProReleaseReadiness(
      corePublicExportPaths: _tenunEntrypointExportPaths('tenun_core.dart'),
      legacyPublicExportPaths: _tenunEntrypointExportPaths('tenun.dart'),
      proPublicExportPaths: _tenunProLibraryExportPaths(),
      proImplementationImportPaths: _tenunProLibraryImportPaths(),
      pathExists: _packagePathExists,
    );

    expect(audit.isClean, isTrue, reason: audit.issues.join('\n'));
    expect(audit.isReadyForImplementationMigration, isFalse);
    expect(audit.isImplementationMigrationComplete, isTrue);
    expect(audit.isReadyForRelease, isTrue);
    expect(audit.hasLegacyPublicApiLeaks, isFalse);
    expect(audit.isReadyForStrictCorePackageRelease, isTrue);
    expect(audit.corePublicApiLeaks, isEmpty);
    expect(audit.proCompatibilityExportLeaks, isEmpty);
    expect(audit.proCompatibilityImportLeaks, isEmpty);
    expect(audit.sourceResidue.hasResidue, isTrue);
    expect(
      audit.sourceResidue.cleanupSourcePaths,
      contains('tenun/lib/charts/heatmap'),
    );
    expect(audit.sourceResidue.sectionIds, contains('enterprise-analytics'));
    expect(audit.distributionReadiness.isReady, isTrue);
    expect(audit.distributionReadiness.channelIds, contains('private_hosted'));
    expect(audit.licenseReadiness.isReady, isTrue);
    expect(audit.licenseReadiness.entitlementNames, contains('financial'));
    expect(audit.legacyPublicApiLeaks, isEmpty);
    expect(audit.packageBoundary.isClean, isTrue);
    expect(audit.migrationReadiness.areAdaptersComplete, isTrue);
    expect(audit.migrationReadiness.isComplete, isTrue);
    expect(audit.manifestValidation.isValid, isTrue);
    expect(audit.toJson()['isClean'], isTrue);
    expect(audit.toJson()['isReadyForRelease'], isTrue);
    expect(audit.toJson()['isReadyForStrictCorePackageRelease'], isTrue);
    expect(
      audit.toJson()['distributionReadiness'],
      containsPair('isReady', true),
    );
    expect(audit.toJson()['licenseReadiness'], containsPair('isReady', true));
    expect(audit.toJson()['proCompatibilityExportLeaks'], isEmpty);
    expect(audit.toJson()['proCompatibilityImportLeaks'], isEmpty);
    expect(audit.toJson()['sourceResidue'], containsPair('hasResidue', true));
  });

  test('source residue audit inventories migrated tenun source paths', () {
    final report = auditTenunProSourceResidue(
      pathExists: (path) {
        return path == 'tenun/lib/charts/heatmap' ||
            path == 'tenun/lib/charts/treemap';
      },
    );

    expect(report.hasResidue, isTrue);
    expect(report.residueCount, 2);
    expect(report.sectionIds, containsAll(['enterprise-analytics']));
    expect(
      report.cleanupSourcePaths,
      containsAll(['tenun/lib/charts/heatmap', 'tenun/lib/charts/treemap']),
    );
    expect(
      report.cleanupPathsBySection['enterprise-analytics'],
      contains('tenun/lib/charts/heatmap'),
    );
    expect(report.toJson(), containsPair('residueCount', 2));
  });

  test('release readiness audit flags commercial exports in apache core', () {
    final audit = auditTenunProReleaseReadiness(
      corePublicExportPaths: const [
        'charts/pie/pie_config.dart',
        'charts/pie/pie_chart_variants.dart',
        'package:tenun/charts/candle/simple_candlestick_chart.dart',
      ],
    );

    expect(audit.isClean, isFalse);
    expect(audit.hasLegacyPublicApiLeaks, isFalse);
    expect(
      audit.corePublicApiLeaks.map((leak) => leak.exportPath),
      containsAll([
        'charts/pie/pie_chart_variants.dart',
        'charts/candle/simple_candlestick_chart.dart',
      ]),
    );
    expect(
      audit.corePublicApiLeaks.map((leak) => leak.exportPath),
      isNot(contains('charts/pie/pie_config.dart')),
    );
  });

  test('release readiness audit flags legacy chart exports in pro barrels', () {
    final audit = auditTenunProReleaseReadiness(
      proPublicExportPaths: const [
        'package:tenun_core/tenun_core.dart',
        'package:tenun/charts/rose/simple_rose_chart.dart',
        'advanced_simple/geometry/simple_rose_chart.dart',
      ],
    );

    expect(audit.isClean, isFalse);
    expect(
      audit.proCompatibilityExportLeaks.map((leak) => leak.exportPath),
      contains('charts/rose/simple_rose_chart.dart'),
    );
    expect(
      audit.proCompatibilityExportLeaks.map((leak) => leak.exportPath),
      isNot(contains('tenun_core.dart')),
    );
    expect(
      audit.issues,
      contains(
        contains('Pro public API exports legacy Tenun chart implementation'),
      ),
    );
    expect(
      audit.toJson()['proCompatibilityExportLeaks'],
      contains(
        containsPair('exportPath', 'charts/rose/simple_rose_chart.dart'),
      ),
    );
  });

  test(
    'release readiness audit flags unsupported legacy chart imports in pro',
    () {
      final audit = auditTenunProReleaseReadiness(
        proImplementationImportPaths: const [
          'package:tenun/charts/bar/simple_bar_chart.dart',
          'package:tenun/charts/heatmap/simple_heatmap_chart.dart',
          'advanced_simple/intensity/simple_continuous_heatmap_chart.dart',
        ],
      );

      expect(audit.isClean, isFalse);
      expect(
        audit.proCompatibilityImportLeaks.map((leak) => leak.importPath),
        contains('charts/heatmap/simple_heatmap_chart.dart'),
      );
      expect(
        audit.proCompatibilityImportLeaks.map((leak) => leak.importPath),
        isNot(contains('charts/bar/simple_bar_chart.dart')),
      );
      expect(
        audit.issues,
        contains(
          contains('Pro implementation imports legacy Tenun chart dependency'),
        ),
      );
      expect(
        audit.toJson()['proCompatibilityImportLeaks'],
        contains(
          containsPair(
            'importPath',
            'charts/heatmap/simple_heatmap_chart.dart',
          ),
        ),
      );
    },
  );

  test('classifies Apache core and commercial pro chart types', () {
    expect(
      tenunChartLicenseTierForType(ChartType.bar),
      TenunChartLicenseTier.apacheCore,
    );
    expect(
      tenunChartLicenseTierForType(ChartType.line),
      TenunChartLicenseTier.apacheCore,
    );
    expect(
      tenunChartLicenseTierForType(ChartType.candlestick),
      TenunChartLicenseTier.commercialPro,
    );
    expect(
      tenunChartLicenseTierForType(ChartType.heatmap),
      TenunChartLicenseTier.commercialPro,
    );

    expect(isTenunApacheCoreChartType(ChartType.scatter), isTrue);
    expect(isTenunApacheCoreChartType(ChartType.treemap), isFalse);
    expect(isTenunCommercialProChartType(ChartType.treemap), isTrue);
    expect(isTenunCommercialProChartType(ChartType.pie), isFalse);
  });

  test('tier entries expose pro catalog metadata', () {
    final candlestick = tenunChartTierEntryForType(ChartType.candlestick);
    final bar = tenunChartTierEntryForType(ChartType.bar);

    expect(candlestick, isNotNull);
    expect(candlestick!.tier, TenunChartLicenseTier.commercialPro);
    expect(candlestick.catalogSectionId, 'financial');
    expect(candlestick.isCommercial, isTrue);

    expect(bar, isNotNull);
    expect(bar!.tier, TenunChartLicenseTier.apacheCore);
    expect(bar.catalogSectionId, isNull);
    expect(bar.isCommercial, isFalse);
  });

  test('focused entrypoints can inspect the commercial tier boundary', () {
    expect(
      financial.tenunChartLicenseTierForType(financial.ChartType.candlestick),
      financial.TenunChartLicenseTier.commercialPro,
    );
    expect(
      financial.tenunChartLicenseTierForType(financial.ChartType.bar),
      financial.TenunChartLicenseTier.apacheCore,
    );
    expect(
      financial
          .auditTenunProReleaseReadiness()
          .migrationReadiness
          .areAdaptersComplete,
      isTrue,
    );
  });
}

List<String> _tenunEntrypointExportPaths(String entrypoint) {
  final packageRoot = Directory.current.parent.path;
  final packageName = entrypoint == 'tenun_core.dart' ? 'tenun_core' : 'tenun';
  final entrypointFile = File('$packageRoot/$packageName/lib/$entrypoint');
  final exportPattern = RegExp(r"export\\s+'([^']+)';");
  final source = entrypointFile.readAsStringSync();

  return [
    for (final match in exportPattern.allMatches(source)) match.group(1)!,
  ];
}
List<String> _tenunProLibraryExportPaths() {
  return _tenunProLibraryDirectivePaths(RegExp(r"export\s+'([^']+)'"));
}

List<String> _tenunProLibraryImportPaths() {
  return _tenunProLibraryDirectivePaths(RegExp(r"import\s+'([^']+)'"));
}

List<String> _tenunProLibraryDirectivePaths(RegExp pattern) {
  final libDirectory = Directory('${Directory.current.path}/lib');
  expect(libDirectory.existsSync(), isTrue);

  final paths = <String>[];

  final files =
      libDirectory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final source = file.readAsStringSync();
    paths.addAll([
      for (final match in pattern.allMatches(source)) match.group(1)!,
    ]);
  }

  return List.unmodifiable(paths);
}

bool _packagePathExists(String path) {
  final packageRoot = Directory.current.parent.path;
  final absolutePath = '$packageRoot/$path';

  return File(absolutePath).existsSync() ||
      Directory(absolutePath).existsSync();
}
