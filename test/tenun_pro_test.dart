import 'package:flutter_test/flutter_test.dart';
import 'package:tenun/registry/bundle_core.dart';
import 'package:tenun_pro/tenun_pro.dart';

void main() {
  setUp(TenunProLicenseStore.clear);

  test('exposes financial and enterprise pro APIs', () {
    const candle = SimpleCandlestickData(
      label: 'Q1',
      open: 100,
      high: 118,
      low: 96,
      close: 112,
    );
    const heatmapCell = SimpleHeatmapCell(
      xLabel: 'Mon',
      yLabel: 'Risk',
      value: 42,
    );

    expect(candle.isBullish, isTrue);
    expect(heatmapCell.value, 42);
    expect(tenunProChartsBundle.registrations, isNotEmpty);
    expect(
      tenunEnterpriseChartsBundle.registrations.length,
      greaterThan(tenunProChartsBundle.registrations.length),
    );
    expect(
      tenunProCatalogSectionForType(ChartType.candlestick)?.id,
      'financial',
    );
    expect(
      tenunProCatalogSectionForType(ChartType.treemap)?.id,
      'hierarchy-flow-graph',
    );
  });

  test('keeps pro catalog disjoint from the free core bundle', () {
    final coreTypes = {
      for (final registration in coreChartsBundle.registrations)
        registration.type,
    };
    final overlap = tenunProCatalogTypes.intersection(coreTypes);

    expect(overlap, isEmpty);
    expect(
      tenunProCatalogSections.map((section) => section.id),
      containsAll([
        'financial',
        'enterprise-analytics',
        'hierarchy-flow-graph',
        'business-ai-ml',
      ]),
    );
  });

  test('registers pro chart bundle with optional core charts', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();

      registerTenunProCharts();

      expect(ChartRegistry.isRegistered(ChartType.bar), isTrue);
      expect(ChartRegistry.isRegistered(ChartType.candlestick), isTrue);
      expect(ChartRegistry.isRegistered(ChartType.treemap), isTrue);
      expect(ChartRegistry.isRegistered(ChartType.heatmap), isTrue);
    } finally {
      ChartRegistry.restore(previous);
    }
  });

  test('stores commercial license metadata', () {
    const license = TenunProLicense(
      key: 'local-dev-license',
      customerId: 'acme',
      plan: 'enterprise',
    );

    TenunProLicenseStore.configure(license);

    expect(TenunProLicenseStore.isConfigured, isTrue);
    expect(TenunProLicenseStore.requireConfigured().plan, 'enterprise');
    TenunProLicenseStore.clear();
  });

  test('strict license policy blocks pro registration without a license', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();

      expect(
        () => registerTenunProCharts(
          licensePolicy: TenunProLicensePolicy.requireConfigured,
        ),
        throwsA(isA<TenunProLicenseException>()),
      );

      expect(ChartRegistry.isRegistered(ChartType.bar), isFalse);
      expect(ChartRegistry.isRegistered(ChartType.candlestick), isFalse);
    } finally {
      ChartRegistry.restore(previous);
    }
  });

  test('strict license policy allows configured commercial registration', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();
      TenunProLicenseStore.configure(
        const TenunProLicense(
          key: 'local-dev-license',
          customerId: 'acme',
          plan: 'enterprise',
        ),
      );

      registerTenunProFinancialCharts(
        includeCore: false,
        licensePolicy: TenunProLicensePolicy.requireConfigured,
      );

      expect(ChartRegistry.isRegistered(ChartType.bar), isFalse);
      expect(ChartRegistry.isRegistered(ChartType.candlestick), isTrue);
    } finally {
      ChartRegistry.restore(previous);
    }
  });

  test('strict license policy honors section entitlements', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();
      TenunProLicenseStore.configure(
        const TenunProLicense(
          key: 'financial-only-license',
          plan: 'financial',
          entitlements: {TenunProEntitlement.financial},
        ),
      );

      registerTenunProFinancialCharts(
        includeCore: false,
        licensePolicy: TenunProLicensePolicy.requireConfigured,
      );

      expect(ChartRegistry.isRegistered(ChartType.candlestick), isTrue);
      expect(
        () => registerTenunProEnterpriseAnalyticsCharts(
          includeCore: false,
          licensePolicy: TenunProLicensePolicy.requireConfigured,
        ),
        throwsA(isA<TenunProLicenseException>()),
      );
      expect(ChartRegistry.isRegistered(ChartType.heatmap), isFalse);
    } finally {
      ChartRegistry.restore(previous);
    }
  });

  test('strict full pro registration requires all section entitlements', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();
      TenunProLicenseStore.configure(
        const TenunProLicense(
          key: 'financial-only-license',
          plan: 'financial',
          entitlements: {TenunProEntitlement.financial},
        ),
      );

      expect(
        () => registerTenunProCharts(
          includeCore: false,
          licensePolicy: TenunProLicensePolicy.requireConfigured,
        ),
        throwsA(isA<TenunProLicenseException>()),
      );

      expect(ChartRegistry.isRegistered(ChartType.candlestick), isFalse);
      expect(ChartRegistry.isRegistered(ChartType.heatmap), isFalse);
    } finally {
      ChartRegistry.restore(previous);
    }
  });

  test('strict license policy rejects expired commercial license', () {
    final previous = ChartRegistry.snapshot();
    try {
      ChartRegistry.clear();
      TenunProLicenseStore.configure(
        TenunProLicense(
          key: 'expired-local-dev-license',
          plan: 'enterprise',
          expiresAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );

      expect(
        () => registerTenunProFinancialCharts(
          includeCore: false,
          licensePolicy: TenunProLicensePolicy.requireConfigured,
        ),
        throwsA(isA<TenunProLicenseException>()),
      );

      expect(ChartRegistry.isRegistered(ChartType.candlestick), isFalse);
    } finally {
      ChartRegistry.restore(previous);
    }
  });
}
