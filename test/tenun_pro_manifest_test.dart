import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun/registry/bundle_ai_ml.dart' as tenun_ai_ml;
import 'package:tenun/registry/bundle_business.dart' as tenun_business;
import 'package:tenun/registry/bundle_calendar.dart' as tenun_calendar;
import 'package:tenun/registry/bundle_cartesian.dart' as tenun_cartesian;
import 'package:tenun/registry/bundle_common.dart' as tenun_common;
import 'package:tenun/registry/bundle_flow.dart' as tenun_flow;
import 'package:tenun/registry/bundle_geo.dart' as tenun_geo;
import 'package:tenun/registry/bundle_hierarchical.dart' as tenun_hierarchical;
import 'package:tenun/registry/bundle_matrix.dart' as tenun_matrix;
import 'package:tenun/registry/bundle_pie.dart' as tenun_pie;
import 'package:tenun/registry/bundle_radial.dart' as tenun_radial;
import 'package:tenun_pro/tenun_pro.dart';
import 'package:tenun_pro/tenun_pro_financial.dart' as financial;
import 'package:tenun_pro/src/charts/advanced_cartesian.dart'
    as pro_cartesian_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/bar.dart'
    as pro_cartesian_bar_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/bubble.dart'
    as pro_cartesian_bubble_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/combo.dart'
    as pro_cartesian_combo_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/comparison.dart'
    as pro_cartesian_comparison_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/line_area.dart'
    as pro_cartesian_line_area_api;
import 'package:tenun_pro/src/charts/advanced_cartesian/statistical.dart'
    as pro_cartesian_statistical_api;
import 'package:tenun_pro/src/charts/advanced_pie_radial.dart'
    as pro_pie_radial_api;
import 'package:tenun_pro/src/charts/advanced_pie_radial/pie.dart'
    as pro_pie_api;
import 'package:tenun_pro/src/charts/advanced_pie_radial/radial.dart'
    as pro_radial_api;
import 'package:tenun_pro/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart'
    as pro_radial_network_api;
import 'package:tenun_pro/src/charts/business_ai_ml.dart' as pro_business_api;
import 'package:tenun_pro/src/charts/business_ai_ml/ai_ml.dart'
    as pro_ai_ml_api;
import 'package:tenun_pro/src/charts/business_ai_ml/business_metrics.dart'
    as pro_business_metrics_api;
import 'package:tenun_pro/src/charts/enterprise_analytics.dart'
    as pro_enterprise_api;
import 'package:tenun_pro/src/charts/enterprise_analytics/matrix_operational.dart'
    as pro_matrix_api;
import 'package:tenun_pro/src/charts/enterprise_analytics/statistical.dart'
    as pro_statistical_api;
import 'package:tenun_pro/src/charts/financial.dart' as pro_financial_api;
import 'package:tenun_pro/src/charts/financial/candlestick.dart'
    as pro_candlestick_api;
import 'package:tenun_pro/src/charts/financial/trading.dart' as pro_trading_api;
import 'package:tenun_pro/src/charts/hierarchy_flow_graph.dart'
    as pro_hierarchy_api;
import 'package:tenun_pro/src/charts/hierarchy_flow_graph/flow.dart'
    as pro_flow_api;
import 'package:tenun_pro/src/charts/hierarchy_flow_graph/graph.dart'
    as pro_graph_api;
import 'package:tenun_pro/src/charts/hierarchy_flow_graph/hierarchy.dart'
    as pro_hierarchy_only_api;
import 'package:tenun_pro/src/registry/advanced_cartesian.dart'
    as pro_cartesian;
import 'package:tenun_pro/src/registry/advanced_pie_radial.dart'
    as pro_pie_radial;
import 'package:tenun_pro/src/registry/business_ai_ml.dart' as pro_business;
import 'package:tenun_pro/src/registry/enterprise_analytics.dart'
    as pro_enterprise;
import 'package:tenun_pro/src/registry/financial.dart' as pro_financial;
import 'package:tenun_pro/src/registry/hierarchy_flow_graph.dart'
    as pro_hierarchy;

void main() {
  test('manifest maps every pro entitlement to one catalog section', () {
    expect(
      tenunProPackageManifest.entitlements,
      equals(TenunProEntitlement.values.toSet()),
    );
    expect(
      tenunProPackageManifest.sectionIds,
      equals({for (final section in tenunProCatalogSections) section.id}),
    );

    for (final section in tenunProPackageManifest.sections) {
      expect(section.registrations, isNotEmpty);
      expect(section.entitlement.sectionId, section.id);
      expect(section.entitlement.label, section.label);
      expect(tenunProEntitlementForSectionId(section.id), section.entitlement);
      expect(section.bundle.name, section.bundleName);
      expect(section.bundle.registrations, section.registrations);
      expect(section.publicEntrypoint, startsWith('package:tenun_pro/'));
      expect(section.publicEntrypointPath, startsWith('tenun_pro/lib/'));
      expect(section.publicEntrypointPath, endsWith('.dart'));
      expect(section.usesUmbrellaEntrypoint, isFalse);
      expect(_packagePathExists(section.publicEntrypointPath), isTrue);
      expect(
        section.toJson(),
        containsPair('publicEntrypointPath', section.publicEntrypointPath),
      );
      expect(section.toJson(), containsPair('usesUmbrellaEntrypoint', false));
      expect(section.sourcePaths, isNotEmpty);
      expect(section.currentSourcePaths, isNotEmpty);
      expect(section.targetPaths, isNotEmpty);
      expect(section.targetImplementationPackage.packageName, 'tenun_pro');
      expect(section.currentImplementationPackage.packageName, 'tenun_pro');
      expect(section.needsSourceMigration, isFalse);
      expect(section.currentSourcePaths, equals(section.targetPaths));
    }
  });

  test('manifest can resolve commercial chart types and entrypoints', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );
    final heatmapSection = tenunProManifestSectionForType(ChartType.heatmap);
    final candlestickSection = tenunProManifestSectionForType(
      ChartType.candlestick,
    );

    expect(financialSection.id, 'financial');
    expect(
      financialSection.publicEntrypoint,
      'package:tenun_pro/tenun_pro_financial.dart',
    );
    expect(
      heatmapSection?.entitlement,
      TenunProEntitlement.enterpriseAnalytics,
    );
    expect(candlestickSection?.entitlement, TenunProEntitlement.financial);
  });

  test('entrypoint profiles expose commercial package metadata', () {
    expect(
      tenunProEntrypointProfiles.map((profile) => profile.id),
      equals([
        for (final section in tenunProPackageManifest.sections) section.id,
      ]),
    );

    final financialProfile = tenunProFinancialEntrypointProfile;
    final heatmapProfile = tenunProEntrypointProfileForType(ChartType.heatmap);
    final advancedProfile = tenunProAdvancedCartesianEntrypointProfile;

    expect(financialProfile.entitlement, TenunProEntitlement.financial);
    expect(financialProfile.packageName, 'tenun_pro');
    expect(
      financialProfile.packageInstall.flutterPubAddCommand,
      'flutter pub add tenun_pro',
    );
    expect(
      financialProfile.packageInstall.recommendedDistribution.id,
      'private_hosted',
    );
    expect(
      financialProfile.packageInstall.distributionOptions.map(
        (option) => option.id,
      ),
      equals(['private_hosted', 'premium_git']),
    );
    expect(
      financialProfile.packageInstall.distributionOptions.every(
        (option) => option.requiresAuthentication,
      ),
      isTrue,
    );
    expect(
      financialProfile.packageInstall.privateHostedPubspecSnippet,
      contains('hosted: https://pub.your-company.example'),
    );
    expect(
      financialProfile.packageInstall.gitPubspecSnippet,
      contains('git@github.com:your-org/tenun_pro.git'),
    );
    expect(
      financialProfile.publicEntrypoint,
      financialProfile.section.publicEntrypoint,
    );
    expect(
      financialProfile.publicEntrypointPath,
      'tenun_pro/lib/tenun_pro_financial.dart',
    );
    expect(
      financialProfile.importStatement,
      "import 'package:tenun_pro/tenun_pro_financial.dart';",
    );
    expect(financialProfile.bundle.name, 'tenun_pro_financial');
    expect(financialProfile.bundleGetterName, 'tenunProFinancialChartsBundle');
    expect(
      financialProfile.registrationFunctionName,
      'registerTenunProFinancialCharts',
    );
    expect(
      financialProfile.quickStart.permissiveRegistrationCall,
      'registerTenunProFinancialCharts();',
    );
    expect(
      financialProfile.quickStart.strictSetupSnippet,
      contains('TenunProLicenseStore.configure'),
    );
    expect(
      financialProfile.quickStart.strictSetupSnippet,
      contains('TenunProEntitlement.financial'),
    );
    expect(
      financialProfile.quickStart.licenseSetupSnippet,
      contains('TenunProLicenseStore.configure'),
    );
    expect(
      financialProfile.quickStart.licensePolicyName,
      'TenunProLicensePolicy.requireConfigured',
    );
    expect(
      financialProfile.quickStart.requiredEntitlementReference,
      'TenunProEntitlement.financial',
    );
    expect(
      financialProfile.onboardingGuide.stepIds,
      equals([
        'install_package',
        'configure_license',
        'import_entrypoint',
        'register_charts',
        'verify_scope',
      ]),
    );
    expect(
      financialProfile.onboardingGuide.summary,
      contains('Financial onboarding uses Private hosted pub'),
    );
    expect(
      financialProfile.onboardingGuide.steps
          .firstWhere((step) => step.id == 'configure_license')
          .snippet,
      contains('TenunProEntitlement.financial'),
    );
    expect(
      financialProfile.onboardingGuide.steps
          .firstWhere((step) => step.id == 'register_charts')
          .snippet,
      contains('registerTenunProFinancialCharts'),
    );
    expect(financialProfile.chartTypes, contains(ChartType.candlestick));
    expect(financialProfile.chartTypeNames, contains('candlestick'));
    expect(financialProfile.requiresCommercialLicense, isTrue);
    expect(financialProfile.usesUmbrellaEntrypoint, isFalse);
    expect(
      heatmapProfile?.entitlement,
      TenunProEntitlement.enterpriseAnalytics,
    );
    expect(advancedProfile.usesUmbrellaEntrypoint, isFalse);
    expect(
      advancedProfile.publicEntrypoint,
      'package:tenun_pro/tenun_pro_advanced_cartesian.dart',
    );
    expect(
      advancedProfile.registrationFunctionName,
      'registerTenunProAdvancedCartesianCharts',
    );
    expect(
      tenunProEntrypointProfileForUri(
        'package:tenun_pro/tenun_pro_financial.dart',
      )?.entitlement,
      TenunProEntitlement.financial,
    );
    expect(tenunProEntrypointProfileForUri(' package:missing '), isNull);

    expect(
      financialProfile.toJson(),
      containsPair('requiredEntitlements', ['financial']),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'publicEntrypoint',
        'package:tenun_pro/tenun_pro_financial.dart',
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'publicEntrypointPath',
        'tenun_pro/lib/tenun_pro_financial.dart',
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'packageInstall',
        containsPair('flutterPubAddCommand', 'flutter pub add tenun_pro'),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'packageInstall',
        containsPair(
          'recommendedDistribution',
          containsPair('id', 'private_hosted'),
        ),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'packageInstall',
        containsPair(
          'distributionOptions',
          contains(containsPair('id', 'premium_git')),
        ),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair('usesUmbrellaEntrypoint', false),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'registrationFunctionName',
        'registerTenunProFinancialCharts',
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'quickStart',
        containsPair(
          'permissiveRegistrationCall',
          'registerTenunProFinancialCharts();',
        ),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'quickStart',
        containsPair(
          'licensePolicyName',
          'TenunProLicensePolicy.requireConfigured',
        ),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'onboardingGuide',
        containsPair('stepIds', [
          'install_package',
          'configure_license',
          'import_entrypoint',
          'register_charts',
          'verify_scope',
        ]),
      ),
    );
    expect(
      financialProfile.toJson(),
      containsPair(
        'onboardingGuide',
        containsPair(
          'recommendedDistribution',
          containsPair('id', 'private_hosted'),
        ),
      ),
    );
  });

  test(
    'distribution readiness covers commercial entrypoint install channels',
    () {
      final report = auditTenunProDistributionReadiness();
      final emptyReport = auditTenunProDistributionReadiness(
        profiles: const [],
      );

      expect(report.isReady, isTrue, reason: report.issueMessages.join('\n'));
      expect(report.entrypointCount, tenunProEntrypointProfiles.length);
      expect(report.channelIds, equals(['private_hosted', 'premium_git']));
      expect(report.hasPrivateHostedDistribution, isTrue);
      expect(report.hasPremiumGitDistribution, isTrue);
      expect(report.hasRecommendedPrivateHostedDistribution, isTrue);
      expect(report.summary, contains('commercial entrypoints expose'));

      final privateHosted = report.channelCoverage.firstWhere(
        (coverage) => coverage.id == 'private_hosted',
      );
      expect(privateHosted.profileCount, tenunProEntrypointProfiles.length);
      expect(privateHosted.profileIds, contains('financial'));
      expect(privateHosted.requiresAuthentication, isTrue);

      expect(report.toJson(), containsPair('isReady', true));
      expect(
        report.toJson(),
        containsPair('channelIds', ['private_hosted', 'premium_git']),
      );
      expect(
        report.toJson(),
        containsPair(
          'channelCoverage',
          contains(containsPair('id', 'private_hosted')),
        ),
      );
      expect(report.toJson(), containsPair('issues', isEmpty));

      expect(emptyReport.isReady, isFalse);
      expect(
        emptyReport.issues.map((issue) => issue.code),
        contains('missing_entrypoint_profiles'),
      );
    },
  );

  test('license readiness covers commercial entrypoint entitlements', () {
    final report = auditTenunProLicenseReadiness();
    final emptyReport = auditTenunProLicenseReadiness(profiles: const []);

    expect(report.isReady, isTrue, reason: report.issueMessages.join('\n'));
    expect(report.entrypointCount, tenunProEntrypointProfiles.length);
    expect(report.entitlementNames, contains('financial'));
    expect(report.usesStrictPolicy, isTrue);
    expect(report.coversAllEntitlements, isTrue);
    expect(report.summary, contains('licensed entitlements'));

    final financialCoverage = report.coverage.firstWhere(
      (entry) => entry.profileId == 'financial',
    );
    expect(financialCoverage.entitlements, ['financial']);
    expect(
      financialCoverage.licensePolicyName,
      'TenunProLicensePolicy.requireConfigured',
    );
    expect(financialCoverage.requiresCommercialLicense, isTrue);
    expect(financialCoverage.hasLicenseSetupStep, isTrue);
    expect(financialCoverage.hasStrictRegistration, isTrue);

    expect(report.toJson(), containsPair('isReady', true));
    expect(
      report.toJson(),
      containsPair('entitlements', contains('financial')),
    );
    expect(
      report.toJson(),
      containsPair(
        'coverage',
        contains(containsPair('profileId', 'financial')),
      ),
    );

    expect(emptyReport.isReady, isFalse);
    expect(
      emptyReport.issues.map((issue) => issue.code),
      contains('missing_entrypoint_profiles'),
    );
  });

  test('financial section uses pro-owned registrations', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );

    expect(
      financialSection.currentRegistrationPackage.packageName,
      'tenun_pro',
    );
    expect(financialSection.needsRegistrationMigration, isFalse);
    expect(
      financialSection.registrations.first,
      same(pro_financial.tenunProCandlestickRegistration),
    );
    expect(
      financialSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_financial.tenunProFinancialTypes),
    );
  });

  test('advanced sections use pro-owned registration adapters', () {
    final cartesianSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.advancedCartesian,
    );
    final pieRadialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.advancedPieRadial,
    );

    expect(
      cartesianSection.currentRegistrationPackage.packageName,
      'tenun_pro',
    );
    expect(
      pieRadialSection.currentRegistrationPackage.packageName,
      'tenun_pro',
    );
    expect(cartesianSection.needsRegistrationMigration, isFalse);
    expect(pieRadialSection.needsRegistrationMigration, isFalse);
    expect(
      cartesianSection.registrations.first,
      same(pro_cartesian.tenunProBubbleRegistration),
    );
    expect(
      cartesianSection.registrations.first,
      isNot(same(tenun_cartesian.bubbleRegistration)),
    );
    expect(
      cartesianSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_cartesian.tenunProAdvancedCartesianTypes),
    );
    expect(
      cartesianSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.histogram,
      ),
      same(pro_cartesian.tenunProHistogramRegistration),
    );
    expect(
      pro_cartesian.tenunProHistogramRegistration,
      isNot(same(tenun_cartesian.histogramRegistration)),
    );
    expect(
      pieRadialSection.registrations.first,
      same(pro_pie_radial.tenunProHalfDonutRegistration),
    );
    expect(
      pieRadialSection.registrations.first,
      isNot(same(tenun_pie.halfDonutRegistration)),
    );
    expect(
      pieRadialSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_pie_radial.tenunProAdvancedPieRadialTypes),
    );
    expect(
      pieRadialSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.customizedPie,
      ),
      same(pro_pie_radial.tenunProCustomizedPieRegistration),
    );
    expect(
      pro_pie_radial.tenunProCustomizedPieRegistration,
      isNot(same(tenun_pie.customizedPieRegistration)),
    );
    final halfDonutConfig = pro_pie_radial.tenunProHalfDonutRegistration
        .fromJson({
          'type': 'halfdonut',
          'slices': [
            {'name': 'A', 'value': 10},
          ],
        });
    expect(halfDonutConfig, isA<pro_pie_api.HalfDonutChartConfig>());
    final customizedPieConfig = pro_pie_radial.tenunProCustomizedPieRegistration
        .fromJson({
          'type': 'customizedPie',
          'slices': [
            {'name': 'A', 'value': 10},
          ],
        });
    expect(customizedPieConfig, isA<pro_pie_api.CustomizedPieConfig>());
    final pieLabelAlignConfig = pro_pie_radial.tenunProPieLabelAlignRegistration
        .fromJson({
          'type': 'pieLabelAlign',
          'slices': [
            {'name': 'A', 'value': 10},
          ],
        });
    expect(pieLabelAlignConfig, isA<pro_pie_api.PieLabelAlignConfig>());
    final pieSpecialLabelConfig = pro_pie_radial
        .tenunProPieSpecialLabelRegistration
        .fromJson({
          'type': 'pieSpecialLabel',
          'slices': [
            {'name': 'A', 'value': 10},
          ],
        });
    expect(pieSpecialLabelConfig, isA<pro_pie_api.PieSpecialLabelConfig>());
    final bubbleConfig = pro_cartesian.tenunProBubbleRegistration.fromJson({
      'type': 'bubble',
      'series': [
        {
          'data': [
            {'x': 1, 'y': 2, 'size': 3, 'label': 'A'},
          ],
        },
      ],
    });
    expect(bubbleConfig, isA<pro_cartesian_bubble_api.BubbleChartConfig>());
    final comboConfig = pro_cartesian.tenunProComboRegistration.fromJson({
      'type': 'combo',
      'categories': ['Q1', 'Q2'],
      'series': [
        {
          'name': 'Revenue',
          'seriesType': 'bar',
          'data': ['10', 12],
        },
        {
          'name': 'Margin',
          'seriesType': 'line',
          'yAxis': '1',
          'data': [2.5, '3.1'],
        },
      ],
    });
    expect(comboConfig, isA<pro_cartesian_combo_api.ComboChartConfig>());
    final typedComboConfig =
        comboConfig as pro_cartesian_combo_api.ComboChartConfig;
    expect(typedComboConfig.comboSeries.last.yAxis, 1);
    expect(typedComboConfig.comboSeries.first.values, [10, 12]);
    final histogramConfig = pro_cartesian.tenunProHistogramRegistration
        .fromJson({
          'type': 'histogram',
          'series': [
            {
              'data': [1, 2, 3],
            },
          ],
        });
    expect(
      histogramConfig,
      isA<pro_cartesian_statistical_api.HistogramChartConfig>(),
    );
    final lollipopConfig = pro_cartesian.tenunProLollipopRegistration.fromJson({
      'type': 'lollipop',
      'categories': ['A', 'B'],
      'series': [
        {
          'name': 'Actual',
          'data': [10, 12],
        },
      ],
    });
    expect(
      lollipopConfig,
      isA<pro_cartesian_statistical_api.LollipopChartConfig>(),
    );
    final ridgelineConfig = pro_cartesian.tenunProRidgelineRegistration
        .fromJson({
          'type': 'ridgeline',
          'categories': ['A', 'B'],
          'series': [
            {
              'data': [
                [10, 12],
                [8, 11],
              ],
            },
          ],
        });
    expect(
      ridgelineConfig,
      isA<pro_cartesian_statistical_api.RidgelineChartConfig>(),
    );
    final stripConfig = pro_cartesian.tenunProStripRegistration.fromJson({
      'type': 'strip',
      'categories': ['A', 'B'],
      'series': [
        {
          'data': [
            [10, 12],
            [8, 11],
          ],
        },
      ],
    });
    expect(stripConfig, isA<pro_cartesian_statistical_api.StripChartConfig>());
    final errorBarConfig = pro_cartesian.tenunProErrorBarRegistration.fromJson({
      'type': 'errorBar',
      'categories': ['A', 'B'],
      'series': [
        {
          'data': [
            {'mean': 10, 'lower': 8, 'upper': 12},
          ],
        },
      ],
    });
    expect(
      errorBarConfig,
      isA<pro_cartesian_statistical_api.ErrorBarChartConfig>(),
    );
    final gradientBarConfig = pro_cartesian.tenunProBarGradientRegistration
        .fromJson({
          'type': 'barGradient',
          'series': [
            {
              'data': [1, 2],
            },
          ],
        });
    expect(
      gradientBarConfig,
      isA<pro_cartesian_bar_api.BarGradientChartConfig>(),
    );
    final rainfallConfig = pro_cartesian.tenunProRainfallRegistration.fromJson({
      'type': 'rainfall',
      'categories': ['Mon', 'Tue'],
      'series': [
        {
          'name': 'Rain',
          'data': [12, 18],
        },
      ],
    });
    expect(rainfallConfig, isA<pro_cartesian_bar_api.RainfallChartConfig>());
    final multiXConfig = pro_cartesian.tenunProMultiXAxesRegistration.fromJson({
      'type': 'multiXAxes',
      'xAxes': [
        {
          'label': 'Calendar',
          'categories': ['Jan', 'Feb'],
        },
      ],
      'series': [
        {
          'name': 'Revenue',
          'data': [10, 12],
        },
      ],
    });
    expect(
      multiXConfig,
      isA<pro_cartesian_line_area_api.MultiXAxesChartConfig>(),
    );
    final lineStyleConfig = pro_cartesian.tenunProLineStyleItemRegistration
        .fromJson({
          'type': 'lineStyleItem',
          'categories': ['Jan', 'Feb'],
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
              'lineStyle': {'type': 'dashed'},
            },
          ],
        });
    expect(
      lineStyleConfig,
      isA<pro_cartesian_line_area_api.LineStyleItemConfig>(),
    );
    final largeScaleAreaConfig = pro_cartesian
        .tenunProLargeScaleAreaRegistration
        .fromJson({
          'type': 'largeScaleArea',
          'xData': [0, 1],
          'yData': [10, 12],
        });
    expect(
      largeScaleAreaConfig,
      isA<pro_cartesian_line_area_api.LargeScaleAreaConfig>(),
    );
    final areaTimeAxisConfig = pro_cartesian.tenunProAreaTimeAxisRegistration
        .fromJson({
          'type': 'areaTimeAxis',
          'points': [
            {'time': '2026-01-01T00:00:00.000Z', 'value': 10},
            {'time': '2026-01-02T00:00:00.000Z', 'value': 12},
          ],
        });
    expect(
      areaTimeAxisConfig,
      isA<pro_cartesian_line_area_api.AreaTimeAxisConfig>(),
    );
    final areaPiecesConfig = pro_cartesian.tenunProAreaPiecesRegistration
        .fromJson({
          'type': 'areaPieces',
          'thresholds': [
            {'value': 10, 'color': '#66BB6A'},
          ],
          'series': [
            {
              'name': 'Score',
              'data': [8, 12],
            },
          ],
        });
    expect(
      areaPiecesConfig,
      isA<pro_cartesian_line_area_api.AreaPiecesChartConfig>(),
    );
    final lineGradientConfig = pro_cartesian.tenunProLineGradientRegistration
        .fromJson({
          'type': 'lineGradient',
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
            },
          ],
        });
    expect(
      lineGradientConfig,
      isA<pro_cartesian_line_area_api.LineGradientChartConfig>(),
    );
    final confidenceBandConfig = pro_cartesian
        .tenunProLineConfidenceBandRegistration
        .fromJson({
          'type': 'lineConfidenceBand',
          'points': [
            {'x': 0, 'y': 10, 'lower': 8, 'upper': 12},
            {'x': 1, 'y': 12, 'lower': 10, 'upper': 14},
          ],
        });
    expect(
      confidenceBandConfig,
      isA<pro_cartesian_line_area_api.LineConfidenceBandConfig>(),
    );
    final marklineConfig = pro_cartesian.tenunProLineMarklineRegistration
        .fromJson({
          'type': 'lineMarkline',
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
            },
          ],
          'marklines': [
            {'label': 'Target', 'value': 11},
          ],
        });
    expect(
      marklineConfig,
      isA<pro_cartesian_line_area_api.LineMarklineConfig>(),
    );
    final logAxisConfig = pro_cartesian.tenunProLogAxisRegistration.fromJson({
      'type': 'logAxis',
      'series': [
        {
          'name': 'Traffic',
          'data': [10, 100],
        },
      ],
    });
    expect(
      logAxisConfig,
      isA<pro_cartesian_line_area_api.LogAxisChartConfig>(),
    );
    final functionPlotConfig = pro_cartesian.tenunProFunctionPlotRegistration
        .fromJson({
          'type': 'functionPlot',
          'functions': [
            {'label': 'x^2'},
          ],
        });
    expect(
      functionPlotConfig,
      isA<pro_cartesian_line_area_api.FunctionPlotConfig>(),
    );
    final dynamicTimeSeriesConfig = pro_cartesian
        .tenunProDynamicTimeSeriesRegistration
        .fromJson({'type': 'dynamicTimeSeries'});
    expect(
      dynamicTimeSeriesConfig,
      isA<pro_cartesian_line_area_api.DynamicTimeSeriesConfig>(),
    );
    final intradayLineConfig = pro_cartesian.tenunProIntradayLineRegistration
        .fromJson({
          'type': 'intradayLine',
          'points': [
            {'x': 0, 'y': 10},
            {'x': 1, 'y': 12},
          ],
        });
    expect(
      intradayLineConfig,
      isA<pro_cartesian_line_area_api.IntradayLineConfig>(),
    );
    final lineClickAddConfig = pro_cartesian.tenunProLineClickAddRegistration
        .fromJson({
          'type': 'lineClickAdd',
          'initialX': [0, 1],
          'initialY': [10, 12],
        });
    expect(
      lineClickAddConfig,
      isA<pro_cartesian_line_area_api.LineClickAddConfig>(),
    );
    final slopeConfig = pro_cartesian.tenunProSlopeRegistration.fromJson({
      'type': 'slope',
      'columnLabels': ['Before', 'After'],
      'series': [
        {
          'name': 'Revenue',
          'data': [10, 12],
        },
      ],
    });
    expect(slopeConfig, isA<pro_cartesian_comparison_api.SlopeChartConfig>());
    final dumbbellConfig = pro_cartesian.tenunProDumbbellRegistration.fromJson({
      'type': 'dumbbell',
      'categories': ['Revenue'],
      'series': [
        {
          'name': 'Before',
          'data': [10],
        },
        {
          'name': 'After',
          'data': [12],
        },
      ],
    });
    expect(
      dumbbellConfig,
      isA<pro_cartesian_comparison_api.DumbbellChartConfig>(),
    );
    final areaBumpConfig = pro_cartesian.tenunProAreaBumpRegistration.fromJson({
      'type': 'areaBump',
      'periods': ['Q1', 'Q2'],
      'series': [
        {
          'name': 'Product A',
          'ranks': [1, 2],
        },
      ],
    });
    expect(
      areaBumpConfig,
      isA<pro_cartesian_comparison_api.AreaBumpChartConfig>(),
    );
    expect(
      pieRadialSection.registrations.first,
      same(pro_pie_radial.tenunProHalfDonutRegistration),
    );
    expect(
      pieRadialSection.registrations.first,
      isNot(same(tenun_pie.halfDonutRegistration)),
    );
    expect(
      pieRadialSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_pie_radial.tenunProAdvancedPieRadialTypes),
    );
    expect(
      pieRadialSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.gauge,
      ),
      same(pro_pie_radial.tenunProGaugeRegistration),
    );
    expect(
      pro_pie_radial.tenunProGaugeRegistration,
      isNot(same(tenun_radial.gaugeRegistration)),
    );
    expect(
      pieRadialSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.radar,
      ),
      same(pro_pie_radial.tenunProRadarRegistration),
    );
    expect(
      pro_pie_radial.tenunProRadarRegistration,
      isNot(same(tenun_radial.radarRegistration)),
    );
    expect(
      pro_pie_radial.tenunProPolarBarRegistration,
      isNot(same(tenun_radial.nextPolarBarRegistration)),
    );
    expect(
      pro_pie_radial.tenunProTangentialPolarBarRegistration,
      isNot(same(tenun_radial.tangentialPolarBarRegistration)),
    );
    expect(
      pro_pie_radial.tenunProPolarLineRegistration,
      isNot(same(tenun_radial.polarLineRegistration)),
    );
    expect(
      pro_pie_radial.tenunProRadialRegistration,
      isNot(same(tenun_radial.radialRegistration)),
    );
    expect(
      pro_pie_radial.tenunProBulletRegistration,
      isNot(same(tenun_radial.bulletRegistration)),
    );
    final gaugeConfig = pro_pie_radial.tenunProGaugeRegistration.fromJson({
      'type': 'gauge',
      'value': 72,
    });
    expect(gaugeConfig, isA<pro_radial_api.GaugeChartConfig>());
    final radarConfig = pro_pie_radial.tenunProRadarRegistration.fromJson({
      'type': 'radar',
      'axes': [
        {'name': 'Speed', 'max': 100},
      ],
      'series': [
        {
          'name': 'Unit A',
          'data': [80],
        },
      ],
    });
    expect(radarConfig, isA<pro_radial_api.RadarChartConfig>());
    final polarBarConfig = pro_pie_radial.tenunProPolarBarRegistration.fromJson(
      {
        'type': 'polarBar',
        'categories': ['A'],
        'series': [
          {
            'data': [12],
          },
        ],
      },
    );
    expect(polarBarConfig, isA<pro_radial_api.PolarBarChartConfig>());
    final radialConfig = pro_pie_radial.tenunProRadialRegistration.fromJson({
      'type': 'radial',
      'series': [
        {
          'data': [
            {'label': 'Revenue', 'value': 72, 'max': 100},
          ],
        },
      ],
    });
    expect(radialConfig, isA<pro_radial_api.RadialChartConfig>());
    final bulletConfig = pro_pie_radial.tenunProBulletRegistration.fromJson({
      'type': 'bullet',
      'series': [
        {
          'data': [
            {'label': 'Revenue', 'value': 72, 'target': 80, 'max': 100},
          ],
        },
      ],
    });
    expect(bulletConfig, isA<pro_radial_api.BulletChartConfig>());
  });

  test('enterprise sections use pro-owned registration adapters', () {
    final enterpriseSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.enterpriseAnalytics,
    );
    final hierarchySection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.hierarchyFlowGraph,
    );
    final businessSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.businessAiMl,
    );

    expect(
      enterpriseSection.currentRegistrationPackage.packageName,
      'tenun_pro',
    );
    expect(
      hierarchySection.currentRegistrationPackage.packageName,
      'tenun_pro',
    );
    expect(businessSection.currentRegistrationPackage.packageName, 'tenun_pro');
    expect(enterpriseSection.needsRegistrationMigration, isFalse);
    expect(hierarchySection.needsRegistrationMigration, isFalse);
    expect(businessSection.needsRegistrationMigration, isFalse);
    expect(
      enterpriseSection.registrations.first,
      same(pro_enterprise.tenunProHeatmapRegistration),
    );
    expect(
      enterpriseSection.registrations.first,
      isNot(same(tenun_matrix.heatmapRegistration)),
    );
    expect(
      enterpriseSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.calendar,
      ),
      same(pro_enterprise.tenunProCalendarRegistration),
    );
    expect(
      pro_enterprise.tenunProCalendarRegistration,
      isNot(same(tenun_calendar.calendarRegistration)),
    );
    expect(
      enterpriseSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_enterprise.tenunProEnterpriseAnalyticsTypes),
    );
    expect(
      pro_enterprise.tenunProEnterpriseAnalyticsRegistrationBundles.map(
        (bundle) => bundle.name,
      ),
      equals([
        'tenun_pro_enterprise_matrix',
        'tenun_pro_enterprise_calendar',
        'tenun_pro_enterprise_geo',
        'tenun_pro_enterprise_common',
      ]),
    );
    expect([
      for (final bundle
          in pro_enterprise.tenunProEnterpriseAnalyticsRegistrationBundles)
        ...bundle.registrations,
    ], equals(pro_enterprise.tenunProEnterpriseAnalyticsChartRegistrations));
    expect(
      pro_enterprise.tenunProEnterpriseMatrixChartsBundle.registrations,
      contains(pro_enterprise.tenunProHeatmapRegistration),
    );
    expect(
      pro_enterprise.tenunProEnterpriseCalendarChartsBundle.registrations,
      contains(pro_enterprise.tenunProCalendarRegistration),
    );
    expect(
      pro_enterprise.tenunProEnterpriseGeoChartsBundle.registrations,
      contains(pro_enterprise.tenunProChoroplethRegistration),
    );
    expect(
      pro_enterprise.tenunProEnterpriseCommonChartsBundle.registrations,
      contains(pro_enterprise.tenunProBoxPlotRegistration),
    );
    expect(
      enterpriseSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.boxPlot,
      ),
      same(pro_enterprise.tenunProBoxPlotRegistration),
    );
    expect(
      pro_enterprise.tenunProBoxPlotRegistration,
      isNot(same(tenun_common.boxPlotRegistration)),
    );
    expect(
      pro_enterprise.tenunProViolinRegistration,
      isNot(same(tenun_common.violinAdvancedRegistration)),
    );
    expect(
      pro_enterprise.tenunProChoroplethRegistration,
      isNot(same(tenun_geo.choroplethRegistration)),
    );
    expect(
      pro_enterprise.tenunProSparklineRegistration,
      isNot(same(tenun_common.sparklineRegistration)),
    );
    expect(
      pro_enterprise.tenunProParallelRegistration,
      isNot(same(tenun_common.parallelRegistration)),
    );
    expect(
      pro_enterprise.tenunProWordcloudRegistration,
      isNot(same(tenun_common.wordcloudRegistration)),
    );
    expect(
      pro_enterprise.tenunProCustomRegistration,
      isNot(same(tenun_common.customRegistration)),
    );
    expect(
      enterpriseSection.registrations.firstWhere(
        (registration) => registration.type == ChartType.calendarPie,
      ),
      same(pro_enterprise.tenunProCalendarPieRegistration),
    );
    expect(
      pro_enterprise.tenunProCalendarPieRegistration,
      isNot(same(tenun_calendar.calendarPieRegistration)),
    );
    final sparklineMatrixConfig = pro_enterprise
        .tenunProSparklineMatrixRegistration
        .fromJson({
          'type': 'sparklineMatrix',
          'cells': [
            {
              'label': 'Revenue',
              'values': [10, 12],
            },
          ],
        });
    expect(
      sparklineMatrixConfig,
      isA<pro_cartesian_line_area_api.SparklineMatrixConfig>(),
    );
    final heatmapConfig = pro_enterprise.tenunProHeatmapRegistration.fromJson({
      'type': 'heatmap',
      'data': [
        [1],
      ],
    });
    expect(heatmapConfig, isA<pro_enterprise_api.HeatmapChartConfig>());
    final calendarConfig = pro_enterprise.tenunProCalendarRegistration.fromJson(
      {
        'type': 'calendar',
        'series': [
          {
            'data': [
              {'date': '2026-01-01', 'value': 1},
            ],
          },
        ],
      },
    );
    expect(calendarConfig, isA<pro_enterprise_api.CalendarChartConfig>());
    final calendarPieConfig = pro_enterprise.tenunProCalendarPieRegistration
        .fromJson({'type': 'calendarPie', 'days': []});
    expect(calendarPieConfig, isA<pro_pie_api.CalendarPieChartConfig>());
    final choroplethConfig = pro_enterprise.tenunProChoroplethRegistration
        .fromJson({'type': 'choropleth', 'regions': []});
    expect(choroplethConfig, isA<pro_enterprise_api.ChoroplethChartConfig>());
    final sparklineConfig = pro_enterprise.tenunProSparklineRegistration
        .fromJson({
          'type': 'sparkline',
          'series': [
            {
              'data': [1, 2],
            },
          ],
        });
    expect(sparklineConfig, isA<pro_enterprise_api.SparklineChartConfig>());
    final parallelConfig = pro_enterprise.tenunProParallelRegistration.fromJson(
      {
        'type': 'parallel',
        'axes': ['Speed'],
        'series': [
          {
            'data': [1],
          },
        ],
      },
    );
    expect(parallelConfig, isA<pro_enterprise_api.ParallelChartConfig>());
    final wordcloudConfig = pro_enterprise.tenunProWordcloudRegistration
        .fromJson({
          'type': 'wordcloud',
          'series': [
            {
              'data': [
                {'text': 'Revenue', 'value': 10},
              ],
            },
          ],
        });
    expect(wordcloudConfig, isA<pro_radial_network_api.WordcloudChartConfig>());
    final customConfig = pro_enterprise.tenunProCustomRegistration.fromJson({
      'type': 'custom',
      'data': {'kind': 'plugin'},
    });
    expect(customConfig, isA<pro_enterprise_api.CustomChartConfig>());
    final boxPlotConfig = pro_enterprise.tenunProBoxPlotRegistration.fromJson({
      'type': 'boxPlot',
      'data': [
        [1, 2, 3, 4, 5],
      ],
    });
    expect(boxPlotConfig, isA<pro_enterprise_api.BoxPlotChartConfig>());
    final violinConfig = pro_enterprise.tenunProViolinRegistration.fromJson({
      'type': 'violin',
      'data': [
        [1, 2, 3],
      ],
    });
    expect(violinConfig, isA<pro_enterprise_api.ViolinChartConfig>());
    expect(
      hierarchySection.registrations.first,
      same(pro_hierarchy.tenunProTreemapRegistration),
    );
    expect(
      hierarchySection.registrations.first,
      isNot(same(tenun_hierarchical.treemapRegistration)),
    );
    expect(
      pro_hierarchy.tenunProHierarchyChartsBundle.registrations,
      contains(pro_hierarchy.tenunProTreemapRegistration),
    );
    expect(
      pro_hierarchy.tenunProHierarchyChartRegistrations,
      contains(pro_hierarchy.tenunProSunburstRegistration),
    );
    expect(
      hierarchySection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_hierarchy.tenunProHierarchyFlowGraphTypes),
    );
    expect(
      hierarchySection.registrations.firstWhere(
        (registration) => registration.type == ChartType.sankey,
      ),
      same(pro_hierarchy.tenunProSankeyRegistration),
    );
    expect(
      pro_hierarchy.tenunProFlowChartsBundle.registrations,
      contains(pro_hierarchy.tenunProSankeyRegistration),
    );
    expect(
      pro_hierarchy.tenunProFlowChartRegistrations,
      contains(pro_hierarchy.tenunProWaterfallRegistration),
    );
    expect(
      pro_hierarchy.tenunProSankeyRegistration,
      isNot(same(tenun_flow.nextSankeyRegistration)),
    );
    expect(
      businessSection.registrations.first,
      same(pro_business.tenunProSCurveRegistration),
    );
    expect(
      businessSection.registrations.first,
      isNot(same(tenun_business.sCurveRegistration)),
    );
    expect(
      pro_business.tenunProParetoRegistration,
      isNot(same(tenun_business.paretoRegistration)),
    );
    expect(
      pro_business.tenunProIndicatorRegistration,
      isNot(same(tenun_business.indicatorRegistration)),
    );
    expect(
      pro_business.tenunProConfusionMatrixRegistration,
      isNot(same(tenun_ai_ml.confusionMatrixRegistration)),
    );
    expect(
      pro_business.tenunProRocCurveRegistration,
      isNot(same(tenun_ai_ml.rocCurveRegistration)),
    );
    expect(
      businessSection.registrations
          .map((registration) => registration.type)
          .toSet(),
      equals(pro_business.tenunProBusinessAiMlTypes),
    );
    expect(
      pro_business.tenunProBusinessAiMlRegistrationBundles.map(
        (bundle) => bundle.name,
      ),
      equals(['tenun_pro_business_metrics', 'tenun_pro_ai_ml']),
    );
    expect([
      for (final bundle in pro_business.tenunProBusinessAiMlRegistrationBundles)
        ...bundle.registrations,
    ], equals(pro_business.tenunProBusinessAiMlChartRegistrations));
    expect(
      pro_business.tenunProBusinessMetricChartsBundle.registrations,
      contains(pro_business.tenunProSCurveRegistration),
    );
    expect(
      pro_business.tenunProAiMlChartsBundle.registrations,
      contains(pro_business.tenunProRocCurveRegistration),
    );
  });

  test('financial section uses pro-owned public API adapter', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );
    const candle = pro_financial_api.SimpleCandlestickData(
      label: 'Q1',
      open: 100,
      high: 118,
      low: 96,
      close: 112,
    );

    expect(candle.isBullish, isTrue);
    expect(financialSection.currentPublicApiPackage.packageName, 'tenun_pro');
    expect(financialSection.needsPublicApiMigration, isFalse);
    expect(
      financialSection.publicApiAdapterPath,
      'tenun_pro/lib/src/charts/financial.dart',
    );
  });

  test('financial public API adapter is split into focused barrels', () {
    const candle = pro_candlestick_api.SimpleCandlestickData(
      label: 'Q1',
      open: 100,
      high: 118,
      low: 96,
      close: 112,
    );
    final marketCandle = pro_candlestick_api.CandlestickData(
      open: 100,
      high: 118,
      low: 96,
      close: 112,
      date: DateTime.utc(2026),
    );
    final kagi = pro_trading_api.KagiChartConfig(prices: const [100, 104, 99]);

    expect(candle.isBullish, isTrue);
    expect(marketCandle.close, 112);
    expect(kagi.type, ChartType.kagi);
  });

  test('financial implementation is physically owned by tenun pro', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );

    expect(
      financialSection.currentImplementationPackage.packageName,
      'tenun_pro',
    );
    expect(financialSection.needsSourceMigration, isFalse);
    expect(financialSection.migrationProgress.implementationDone, isTrue);
    expect(
      financialSection.sourcePaths,
      contains(
        'tenun_pro/lib/src/charts/financial/candlestick_ohlc_chart.dart',
      ),
    );
    expect(
      financialSection.sourcePaths,
      isNot(contains('tenun/lib/charts/candle')),
    );
  });

  test(
    'advanced cartesian tracks finalized combo, statistical, bar, bubble, comparison, and line area migration',
    () {
      final cartesianSection = tenunProPackageManifest.sectionForEntitlement(
        TenunProEntitlement.advancedCartesian,
      );

      expect(cartesianSection.needsSourceMigration, isFalse);
      expect(cartesianSection.hasPartialImplementationMigration, isFalse);
      expect(cartesianSection.migrationProgress.implementationDone, isTrue);
      expect(
        cartesianSection.migrationProgress.implementationPartiallyDone,
        isFalse,
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_config.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_gradient_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bar/rainfall_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/multi_x_axes_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/area_time_axis_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_gradient_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/dynamic_time_series_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/comparison/slope_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/comparison/area_bump_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/combo/combo_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/statistical/histogram_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedImplementationPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/statistical/error_bar_chart.dart',
        ),
      );
      expect(
        cartesianSection.migratedSourcePaths,
        contains('tenun/lib/charts/combo'),
      );
      expect(
        cartesianSection.migratedSourcePaths,
        contains('tenun/lib/charts/histogram'),
      );
      expect(
        cartesianSection.migratedSourcePaths,
        contains('tenun/lib/registry/bundle_cartesian.dart'),
      );
      expect(cartesianSection.pendingSourcePaths, isEmpty);
      expect(
        cartesianSection.currentSourcePaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_config.dart',
        ),
      );
      expect(cartesianSection.sourcePaths, contains('tenun/lib/charts/bubble'));
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/bar/bar_chart_variants.dart'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/bar/rainfall_chart.dart'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/line/multi_x_axes_chart.dart'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/area/area_time_axis_chart.dart'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/line/line_area_variants.dart'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/slope/slope_dumbbell_areabump_charts.dart'),
      );
      expect(cartesianSection.sourcePaths, contains('tenun/lib/charts/combo'));
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/histogram'),
      );
      expect(
        cartesianSection.sourcePaths,
        contains('tenun/lib/charts/rigeline'),
      );
      expect(
        cartesianSection.sourcePaths,
        isNot(contains('tenun/lib/charts/scatter')),
      );
      expect(
        cartesianSection.sharedCoreDependencyPaths,
        contains('tenun/lib/charts/scatter'),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bubble/bubble_config.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_gradient_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/multi_x_axes_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/line_gradient_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/comparison/slope_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/combo/combo_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/statistical/histogram_chart.dart',
        ),
      );
      expect(
        cartesianSection.targetPaths,
        contains(
          'tenun_pro/lib/src/charts/advanced_cartesian/statistical/error_bar_chart.dart',
        ),
      );
    },
  );

  test('advanced pie radial tracks completed pie and radial source migration', () {
    final pieRadialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.advancedPieRadial,
    );

    expect(pieRadialSection.needsSourceMigration, isFalse);
    expect(pieRadialSection.hasPartialImplementationMigration, isFalse);
    expect(pieRadialSection.pendingSourcePaths, isEmpty);
    expect(
      pieRadialSection.currentSourcePaths,
      contains(
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/gauge_config.dart',
      ),
    );
    expect(
      pieRadialSection.migratedSourcePaths,
      containsAll([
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
      ]),
    );
    expect(
      pieRadialSection.sharedCoreDependencyPaths,
      contains('tenun/lib/charts/bar/simple_bar_chart.dart'),
    );
    expect(
      pieRadialSection.migratedImplementationPaths,
      contains(
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/gauge_config.dart',
      ),
    );
    expect(
      pieRadialSection.migratedImplementationPaths,
      contains(
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/tangential_polar_bar_chart.dart',
      ),
    );
    expect(
      pieRadialSection.migratedImplementationPaths,
      contains(
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
      ),
    );
    expect(
      pieRadialSection.targetPaths,
      contains(
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/simple_radial_heatmap_chart.dart',
      ),
    );
  });

  test('enterprise analytics tracks completed source and bundle migration', () {
    final enterpriseSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.enterpriseAnalytics,
    );

    expect(enterpriseSection.needsSourceMigration, isFalse);
    expect(enterpriseSection.hasPartialImplementationMigration, isFalse);
    expect(
      enterpriseSection.currentSourcePaths,
      contains('tenun_pro/lib/src/charts/enterprise_analytics/core.dart'),
    );
    expect(
      enterpriseSection.sourcePaths,
      containsAll([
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
      ]),
    );
    expect(
      enterpriseSection.migratedSourcePaths,
      containsAll([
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
      ]),
    );
    expect(enterpriseSection.pendingSourcePaths, isEmpty);
    expect(
      enterpriseSection.migratedImplementationPaths,
      containsAll([
        'tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants/sparkline_matrix_chart.dart',
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core.dart',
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
      ]),
    );
    expect(
      enterpriseSection.targetPaths,
      containsAll([
        'tenun_pro/lib/src/charts/enterprise_analytics/core.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/heatmap_calendar_parallel_charts.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_bubble_matrix_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_heatmap_chart.dart',
        'tenun_pro/lib/src/charts/enterprise_analytics/core/simple_word_cloud_chart.dart',
        'tenun_pro/lib/src/registry/enterprise_analytics/matrix.dart',
      ]),
    );
  });

  test('hierarchy flow graph tracks completed graph source migration', () {
    final hierarchySection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.hierarchyFlowGraph,
    );

    expect(hierarchySection.needsSourceMigration, isFalse);
    expect(hierarchySection.hasPartialImplementationMigration, isFalse);
    expect(
      hierarchySection.currentSourcePaths,
      contains('tenun_pro/lib/src/charts/hierarchy_flow_graph/flow.dart'),
    );
    expect(
      hierarchySection.migratedSourcePaths,
      containsAll([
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
      ]),
    );
    expect(hierarchySection.pendingSourcePaths, isEmpty);
    expect(
      hierarchySection.migratedImplementationPaths,
      containsAll([
        'tenun_pro/lib/src/charts/advanced_pie_radial/radial/network_radial_timeline_wordcloud_charts.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/flow.dart',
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
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/graph/simple_network_graph_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_icicle_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_sunburst_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_tree_diagram_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/simple_treemap_chart.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/sunburst.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap.dart',
        'tenun_pro/lib/src/charts/hierarchy_flow_graph/hierarchy/treemap_chart.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/flow.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/graph.dart',
        'tenun_pro/lib/src/registry/hierarchy_flow_graph/hierarchy.dart',
      ]),
    );
  });

  test('commercial public API adapters are split into focused barrels', () {
    const bubble = pro_cartesian_api.SimpleBubbleChartData(
      label: 'A',
      x: 1,
      y: 2,
      size: 3,
    );
    final histogram =
        pro_cartesian_statistical_api.HistogramChartConfig.fromJson({
          'series': [
            {
              'data': [1, 2, 3],
            },
          ],
        });
    final combo = pro_cartesian_combo_api.ComboChartConfig.fromJson({
      'categories': ['Q1', 'Q2'],
      'series': [
        {
          'name': 'Revenue',
          'seriesType': 'bar',
          'data': ['10', 12],
        },
        {
          'name': 'Margin',
          'seriesType': 'line',
          'yAxis': '1',
          'data': [2.5, '3.1'],
        },
      ],
    });
    final lollipop = pro_cartesian_statistical_api.LollipopChartConfig.fromJson(
      {
        'categories': ['A', 'B'],
        'series': [
          {
            'name': 'Actual',
            'data': [10, 12],
          },
        ],
      },
    );
    final ridgeline =
        pro_cartesian_statistical_api.RidgelineChartConfig.fromJson({
          'categories': ['A', 'B'],
          'series': [
            {
              'data': [
                [10, 12],
                [8, 11],
              ],
            },
          ],
        });
    final strip = pro_cartesian_statistical_api.StripChartConfig.fromJson({
      'categories': ['A', 'B'],
      'series': [
        {
          'data': [
            [10, 12],
            [8, 11],
          ],
        },
      ],
    });
    final errorBar = pro_cartesian_statistical_api.ErrorBarChartConfig.fromJson(
      {
        'categories': ['A', 'B'],
        'series': [
          {
            'data': [
              {'mean': 10, 'lower': 8, 'upper': 12},
            ],
          },
        ],
      },
    );
    final gradientBar = pro_cartesian_bar_api.BarGradientChartConfig.fromJson({
      'series': [
        {
          'data': [1, 2],
        },
      ],
    });
    final rainfall = pro_cartesian_bar_api.RainfallChartConfig.fromJson({
      'categories': ['Mon', 'Tue'],
      'series': [
        {
          'name': 'Rain',
          'data': [12, 18],
        },
      ],
    });
    final multiXAxes =
        pro_cartesian_line_area_api.MultiXAxesChartConfig.fromJson({
          'xAxes': [
            {
              'label': 'Calendar',
              'categories': ['Jan', 'Feb'],
            },
          ],
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
            },
          ],
        });
    final lineStyleItem =
        pro_cartesian_line_area_api.LineStyleItemConfig.fromJson({
          'categories': ['Jan', 'Feb'],
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
              'lineStyle': {'type': 'dashed'},
            },
          ],
        });
    final largeScaleArea =
        pro_cartesian_line_area_api.LargeScaleAreaConfig.fromJson({
          'xData': [0, 1],
          'yData': [10, 12],
        });
    final areaTimeAxis =
        pro_cartesian_line_area_api.AreaTimeAxisConfig.fromJson({
          'points': [
            {'time': '2026-01-01T00:00:00.000Z', 'value': 10},
            {'time': '2026-01-02T00:00:00.000Z', 'value': 12},
          ],
        });
    final lineGradient =
        pro_cartesian_line_area_api.LineGradientChartConfig.fromJson({
          'series': [
            {
              'name': 'Revenue',
              'data': [10, 12],
            },
          ],
        });
    final dynamicTimeSeries = pro_cartesian_line_area_api
        .DynamicTimeSeriesConfig.fromJson({'windowSize': 12});
    final sparklineMatrix =
        pro_cartesian_line_area_api.SparklineMatrixConfig.fromJson({
          'cells': [
            {
              'label': 'Revenue',
              'values': [10, 12],
            },
          ],
        });
    final slope = pro_cartesian_comparison_api.SlopeChartConfig.fromJson({
      'columnLabels': ['Before', 'After'],
      'series': [
        {
          'name': 'Revenue',
          'data': [10, 12],
        },
      ],
    });
    final dumbbell = pro_cartesian_comparison_api.DumbbellChartConfig.fromJson({
      'categories': ['Revenue'],
      'series': [
        {
          'name': 'Before',
          'data': [10],
        },
        {
          'name': 'After',
          'data': [12],
        },
      ],
    });
    final areaBump = pro_cartesian_comparison_api.AreaBumpChartConfig.fromJson({
      'periods': ['Q1', 'Q2'],
      'series': [
        {
          'name': 'Product A',
          'ranks': [1, 2],
        },
      ],
    });
    const focusedBubble = pro_cartesian_bubble_api.SimpleBubbleChartData(
      label: 'B',
      x: 2,
      y: 3,
      size: 4,
    );
    final bubbleConfig = pro_cartesian_bubble_api.BubbleChartConfig.fromJson({
      'series': [
        {
          'data': [
            {'x': 1, 'y': 2, 'size': 3, 'label': 'A'},
          ],
        },
      ],
    });
    final halfDonut = pro_pie_api.HalfDonutChartConfig.fromJson({
      'slices': [
        {'name': 'A', 'value': 10},
      ],
    });
    final customizedPie = pro_pie_api.CustomizedPieConfig.fromJson({
      'slices': [
        {'name': 'A', 'value': 10},
      ],
    });
    final gauge = pro_pie_radial_api.GaugeChartConfig.fromJson({'value': 72});
    final radialGauge = pro_radial_api.GaugeChartConfig.fromJson({'value': 64});
    final tangentialPolarBar = pro_radial_api.TangentialPolarBarConfig.fromJson(
      {
        'categories': ['A', 'B'],
        'series': [
          {
            'data': [12, 18],
          },
        ],
      },
    );
    const heatmapCell = pro_enterprise_api.SimpleHeatmapCell(
      xLabel: 'Mon',
      yLabel: 'Risk',
      value: 42,
    );
    const matrixCell = pro_matrix_api.SimpleHeatmapCell(
      xLabel: 'Tue',
      yLabel: 'Risk',
      value: 37,
    );
    const boxPlot = pro_statistical_api.SimpleBoxPlotData(
      label: 'Revenue',
      values: [100, 120, 140],
    );
    const treemap = pro_hierarchy_api.SimpleTreemapData(
      label: 'Portfolio',
      value: 10,
    );
    const sankey = pro_flow_api.SimpleSankeyNode(id: 'lead', label: 'Lead');
    const graph = pro_graph_api.SimpleNetworkNode(id: 'desk', label: 'Desk');
    const hierarchy = pro_hierarchy_only_api.SimpleTreemapData(
      label: 'Equity',
      value: 8,
    );
    final indicator = pro_business_api.IndicatorChartConfig(
      value: 42,
      label: 'Revenue',
    );
    final metricsIndicator = pro_business_metrics_api.IndicatorChartConfig(
      value: 18,
      label: 'Margin',
    );
    final roc = pro_ai_ml_api.ROCCurveChartConfig.fromJson({
      'series': [
        {
          'name': 'Model',
          'data': [
            {'x': 0, 'y': 0},
            {'x': 1, 'y': 1},
          ],
        },
      ],
    });

    expect(bubble.size, 3);
    expect(histogram.type, ChartType.histogram);
    expect(combo.type, ChartType.combo);
    expect(combo.comboSeries.last.yAxis, 1);
    expect(lollipop.type, ChartType.lollipop);
    expect(ridgeline.type, ChartType.ridgeline);
    expect(strip.type, ChartType.strip);
    expect(errorBar.type, ChartType.errorBar);
    expect(gradientBar.type, ChartType.barGradient);
    expect(rainfall.type, ChartType.rainfall);
    expect(multiXAxes.type, ChartType.multiXAxes);
    expect(lineStyleItem.type, ChartType.lineStyleItem);
    expect(largeScaleArea.type, ChartType.largeScaleArea);
    expect(areaTimeAxis.type, ChartType.areaTimeAxis);
    expect(lineGradient.type, ChartType.lineGradient);
    expect(dynamicTimeSeries.type, ChartType.dynamicTimeSeries);
    expect(sparklineMatrix.type, ChartType.sparklineMatrix);
    expect(slope.type, ChartType.slope);
    expect(dumbbell.type, ChartType.dumbbell);
    expect(areaBump.type, ChartType.areaBump);
    expect(focusedBubble.size, 4);
    expect(bubbleConfig.type, ChartType.bubble);
    expect(halfDonut.type, ChartType.halfDonut);
    expect(customizedPie.type, ChartType.customizedPie);
    expect(gauge.type, ChartType.gauge);
    expect(radialGauge.value, 64);
    expect(tangentialPolarBar.type, ChartType.tangentialPolarBar);
    expect(heatmapCell.value, 42);
    expect(matrixCell.value, 37);
    expect(boxPlot.label, 'Revenue');
    expect(treemap.value, 10);
    expect(sankey.label, 'Lead');
    expect(graph.id, 'desk');
    expect(hierarchy.label, 'Equity');
    expect(indicator.type, ChartType.indicator);
    expect(metricsIndicator.label, 'Margin');
    expect(roc.type, ChartType.rocCurve);
  });

  test('migration progress reflects finalized implementation ownership', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );
    final cartesianSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.advancedCartesian,
    );
    final pieRadialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.advancedPieRadial,
    );
    final enterpriseSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.enterpriseAnalytics,
    );
    final hierarchySection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.hierarchyFlowGraph,
    );
    final businessSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.businessAiMl,
    );
    final progress = financialSection.migrationProgress;
    final audit = auditTenunProSourceSplit();

    expect(progress.publicApiDone, isTrue);
    expect(progress.registrationDone, isTrue);
    expect(progress.implementationDone, isTrue);
    expect(progress.completedStepCount, 3);
    expect(progress.totalStepCount, 3);
    expect(progress.fractionComplete, 1);
    expect(progress.isComplete, isTrue);
    expect(progress.summary, '3/3 migration layers complete');
    expect(cartesianSection.migrationProgress.completedStepCount, 3);
    expect(
      cartesianSection.migrationProgress.implementationPartiallyDone,
      isFalse,
    );
    expect(
      cartesianSection.migrationProgress
          .toJson()['migratedImplementationPathCount'],
      greaterThan(0),
    );
    expect(
      cartesianSection.migrationProgress.toJson()['migratedSourcePathCount'],
      greaterThan(0),
    );
    expect(
      cartesianSection.migrationProgress.toJson()['pendingSourcePathCount'],
      0,
    );
    expect(pieRadialSection.migrationProgress.completedStepCount, 3);
    expect(audit.sectionProgress['financial']?.completedStepCount, 3);
    expect(enterpriseSection.migrationProgress.completedStepCount, 3);
    expect(
      enterpriseSection.migrationProgress.implementationPartiallyDone,
      isFalse,
    );
    expect(hierarchySection.migrationProgress.completedStepCount, 3);
    expect(businessSection.migrationProgress.completedStepCount, 3);
    expect(
      businessSection.migrationProgress.implementationPartiallyDone,
      isFalse,
    );
    expect(
      businessSection.migrationProgress
          .toJson()['migratedImplementationPathCount'],
      greaterThan(0),
    );
    expect(
      businessSection.migrationProgress.toJson()['migratedSourcePathCount'],
      businessSection.sourcePaths.length,
    );
    expect(
      businessSection.migrationProgress.toJson()['pendingSourcePathCount'],
      0,
    );
    expect(audit.averageProgress, greaterThan(0));
    expect(
      audit.toJson()['sectionProgress']['financial']['completedStepCount'],
      3,
    );
    expect(audit.averageProgress, 1);
  });

  test('migration readiness reports completed implementation ownership', () {
    final report = auditTenunProMigrationReadiness();
    final auditReport = auditTenunProSourceSplit().readinessReport;
    final layerStatuses = {
      for (final status in report.layerStatuses) status.layer: status,
    };

    expect(report.areAdaptersComplete, isTrue);
    expect(report.isImplementationReady, isFalse);
    expect(report.isComplete, isTrue);
    expect(report.nextImplementationSection, isNull);
    expect(report.nextImplementationBatch, isNull);
    expect(report.summary, 'All Tenun Pro sections are physically migrated.');
    expect(report.recommendedNextSourcePaths, isEmpty);
    expect(report.recommendedNextTargetPaths, isEmpty);
    expect(report.recommendedNextSharedCoreDependencyPaths, isEmpty);
    expect(
      layerStatuses[TenunProSourceMigrationLayer.publicApi]?.isComplete,
      isTrue,
    );
    expect(
      layerStatuses[TenunProSourceMigrationLayer.registration]?.isComplete,
      isTrue,
    );
    expect(
      layerStatuses[TenunProSourceMigrationLayer.implementation]?.pendingCount,
      0,
    );
    expect(
      layerStatuses[TenunProSourceMigrationLayer.implementation]
          ?.completedSectionIds,
      containsAll([
        'advanced-cartesian',
        'advanced-pie-radial',
        'financial',
        'enterprise-analytics',
        'hierarchy-flow-graph',
        'business-ai-ml',
      ]),
    );
    expect(report.toJson()['nextImplementationSectionId'], isNull);
    expect(report.toJson()['nextImplementationBatch'], isNull);
    expect(
      auditReport.nextImplementationSection,
      report.nextImplementationSection,
    );
  });

  test('manifest validation passes structural and current path checks', () {
    final report = tenunProPackageManifest.validate(
      pathExists: _packagePathExists,
    );

    expect(
      report.isValid,
      isTrue,
      reason: report.issues
          .map((issue) => '${issue.code}: ${issue.message}')
          .join('\n'),
    );
    expect(report.issues, isEmpty);
    expect(report.issuesBySection, isEmpty);
    expect(report.toJson()['isValid'], isTrue);
  });

  test('manifest validation flags missing public entrypoint files', () {
    final financialEntrypointPath = tenunProPackageManifest
        .sectionForEntitlement(TenunProEntitlement.financial)
        .publicEntrypointPath;
    final report = tenunProPackageManifest.validate(
      pathExists: (path) {
        if (path == financialEntrypointPath) {
          return false;
        }
        return _packagePathExists(path);
      },
    );

    expect(report.isValid, isFalse);
    expect(
      report.errors.map((issue) => issue.code),
      contains('missing_public_entrypoint_path'),
    );
    expect(
      report.errors
          .firstWhere((issue) => issue.code == 'missing_public_entrypoint_path')
          .path,
      financialEntrypointPath,
    );
  });

  test('manifest validation rejects umbrella-only public entrypoints', () {
    final financialSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.financial,
    );
    final manifest = TenunProPackageManifest(
      sections: [
        _sectionWithPublicEntrypoint(
          financialSection,
          'package:tenun_pro/tenun_pro.dart',
        ),
      ],
    );
    final report = manifest.validate(pathExists: _packagePathExists);

    expect(report.isValid, isFalse);
    expect(
      report.errors.map((issue) => issue.code),
      contains('umbrella_public_entrypoint'),
    );

    final issue = report.errors.firstWhere(
      (issue) => issue.code == 'umbrella_public_entrypoint',
    );
    expect(issue.sectionId, financialSection.id);
    expect(issue.path, 'tenun_pro/lib/tenun_pro.dart');
  });

  test('full pro bundle follows manifest registrations', () {
    final manifestTypes = {
      for (final registration in tenunProPackageManifest.registrations)
        registration.type,
    };
    final bundleTypes = {
      for (final registration in tenunProChartsBundle.registrations)
        registration.type,
    };

    expect(bundleTypes, manifestTypes);
    expect(tenunProPackageManifest.chartTypes, contains(ChartType.candlestick));
    expect(tenunProPackageManifest.chartTypes, contains(ChartType.heatmap));
    expect(tenunProPackageManifest.chartTypes, isNot(contains(ChartType.bar)));
  });

  test('pro exports do not expose core commercial registry bundles', () {
    final packageRoot = Directory.current.parent.path;
    final exports = File(
      '$packageRoot/tenun_pro/lib/src/tenun_pro_exports.dart',
    ).readAsStringSync();

    expect(exports, isNot(contains("export 'package:tenun/registry/bundle_")));
  });

  test('source split audit tracks completed physical migration ownership', () {
    final audit = auditTenunProSourceSplit();

    expect(audit.isFullyMigrated, isTrue);
    expect(audit.pendingSections, isEmpty);
    expect(
      audit.migratedSections.map((section) => section.id),
      containsAll([
        'advanced-cartesian',
        'advanced-pie-radial',
        'financial',
        'enterprise-analytics',
        'hierarchy-flow-graph',
        'business-ai-ml',
      ]),
    );
    expect(
      audit.migratedPublicApiSections.map((section) => section.id),
      containsAll([
        'advanced-cartesian',
        'advanced-pie-radial',
        'financial',
        'enterprise-analytics',
        'hierarchy-flow-graph',
        'business-ai-ml',
      ]),
    );
    expect(audit.pendingPublicApiSections, isEmpty);
    expect(audit.isPublicApiFullyMigrated, isTrue);
    expect(audit.partiallyMigratedSections, isEmpty);
    expect(audit.toJson()['partiallyMigratedSectionIds'], isEmpty);
    expect(
      audit.toJson()['sharedCoreDependencyPaths'],
      contains('tenun/lib/charts/scatter'),
    );
    expect(
      audit.toJson()['sharedCoreDependencyPaths'],
      contains('tenun/lib/charts/bar/simple_bar_chart.dart'),
    );
    expect(
      audit.pendingPublicApiSections.map((section) => section.id),
      isNot(contains('financial')),
    );
    expect(
      audit.migratedRegistrationSections.map((section) => section.id),
      containsAll([
        'advanced-cartesian',
        'advanced-pie-radial',
        'financial',
        'enterprise-analytics',
        'hierarchy-flow-graph',
        'business-ai-ml',
      ]),
    );
    expect(audit.pendingRegistrationSections, isEmpty);
    expect(audit.isRegistrationFullyMigrated, isTrue);
    expect(
      audit.pendingRegistrationSections.map((section) => section.id),
      isNot(contains('financial')),
    );
    expect(audit.pendingChartTypeCount, 0);
    expect(audit.pendingChartTypes, isEmpty);
    expect(audit.toJson()['pendingSectionIds'], isEmpty);
  });

  test('source split audit reports no ordered actionable migration batches', () {
    final audit = auditTenunProSourceSplit();
    final batches = audit.migrationBatches;
    final businessSection = tenunProPackageManifest.sectionForEntitlement(
      TenunProEntitlement.businessAiMl,
    );

    expect(batches, isEmpty);
    expect(audit.nextBatch, isNull);
    expect(audit.nextSection, isNull);
    expect(businessSection.pendingSourcePaths, isEmpty);
    expect(
      businessSection.currentSourcePaths,
      contains(
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_config.dart',
      ),
    );
    expect(
      businessSection.migratedSourcePaths,
      containsAll([
        'tenun/lib/charts/ai_ml',
        'tenun/lib/charts/indicator',
        'tenun/lib/charts/pareto',
        'tenun/lib/charts/s_curve',
        'tenun/lib/registry/bundle_ai_ml.dart',
        'tenun/lib/registry/bundle_business.dart',
      ]),
    );
    expect(
      businessSection.migratedImplementationPaths,
      contains('tenun_pro/lib/src/charts/business_ai_ml'),
    );
    expect(
      businessSection.migratedImplementationPaths,
      contains(
        'tenun_pro/lib/src/charts/business_ai_ml/ai_ml/roc_curve_config.dart',
      ),
    );
    expect(
      businessSection.migratedImplementationPaths,
      contains(
        'tenun_pro/lib/src/charts/business_ai_ml/business_metrics/simple_pareto_chart.dart',
      ),
    );
    expect(
      businessSection.migratedImplementationPaths,
      contains('tenun_pro/lib/src/registry/business_ai_ml/ai_ml.dart'),
    );
    expect(
      audit.migratedSections.map((section) => section.id),
      contains('financial'),
    );
    expect(audit.toJson()['nextSectionId'], isNull);
    expect(audit.toJson()['migrationBatches'], isEmpty);
  });

  test('focused entrypoints expose the shared manifest', () {
    expect(
      financial.tenunProPackageManifest
          .sectionForEntitlement(financial.TenunProEntitlement.financial)
          .id,
      'financial',
    );
    expect(
      financial.auditTenunProMigrationReadiness().nextImplementationSection?.id,
      isNull,
    );
  });
}

TenunProManifestSection _sectionWithPublicEntrypoint(
  TenunProManifestSection section,
  String publicEntrypoint,
) {
  return TenunProManifestSection(
    catalogSection: section.catalogSection,
    entitlement: section.entitlement,
    bundleName: section.bundleName,
    publicEntrypoint: publicEntrypoint,
    sourcePaths: section.sourcePaths,
    targetPaths: section.targetPaths,
    migrationPhase: section.migrationPhase,
    registrationsOverride: section.registrationsOverride,
    migratedImplementationPaths: section.migratedImplementationPaths,
    migratedSourcePaths: section.migratedSourcePaths,
    sharedCoreDependencyPaths: section.sharedCoreDependencyPaths,
    currentImplementationPackage: section.currentImplementationPackage,
    targetImplementationPackage: section.targetImplementationPackage,
    currentPublicApiPackage: section.currentPublicApiPackage,
    targetPublicApiPackage: section.targetPublicApiPackage,
    currentRegistrationPackage: section.currentRegistrationPackage,
    targetRegistrationPackage: section.targetRegistrationPackage,
    publicApiAdapterPath: section.publicApiAdapterPath,
  );
}

bool _packagePathExists(String path) {
  final packageRoot = Directory.current.parent.path;
  final absolutePath = '$packageRoot/$path';

  return File(absolutePath).existsSync() ||
      Directory(absolutePath).existsSync();
}
