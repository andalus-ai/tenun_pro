import 'package:tenun/core/chart_registry.dart';
import 'package:tenun/registry/chart_registration_bundle.dart' as tenun;

import 'tenun_pro_license.dart';
import 'tenun_pro_manifest.dart';

RegistrationBundle _bundleForEntitlement(TenunProEntitlement entitlement) {
  return tenunProPackageManifest.sectionForEntitlement(entitlement).bundle;
}

final tenunProAdvancedCartesianChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.advancedCartesian,
);

final tenunProAdvancedPieRadialChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.advancedPieRadial,
);

final tenunProFinancialChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.financial,
);

final tenunProEnterpriseAnalyticsChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.enterpriseAnalytics,
);

final tenunProHierarchyFlowGraphChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.hierarchyFlowGraph,
);

final tenunProBusinessAiMlChartsBundle = _bundleForEntitlement(
  TenunProEntitlement.businessAiMl,
);

/// Commercial/pro chart bundle for financial and enterprise use cases.
///
/// This bundle intentionally excludes the Apache/free core registrations.
/// Apps that want the complete product surface can call
/// [registerTenunProCharts] with `includeCore: true`.
final tenunProChartsBundle = RegistrationBundle(
  name: 'tenun_pro',
  description:
      'Commercial financial and enterprise charts: advanced cartesian, '
      'financial, statistical, matrix, hierarchical, flow, graph, calendar, '
      'geo, business, and AI/ML families.',
  registrations: tenunProPackageManifest.registrations,
);

/// Convenience bundle for applications that want the full commercial surface.
final tenunEnterpriseChartsBundle = RegistrationBundle(
  name: 'tenun_enterprise',
  description: 'Tenun core plus all Tenun Pro commercial chart families.',
  registrations: [
    ...tenun.coreChartsBundle.registrations,
    ...tenunProChartsBundle.registrations,
  ],
);

void registerTenunProCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProBundles(
    [tenunProChartsBundle],
    includeCore: includeCore,
    licensePolicy: licensePolicy,
    requiredEntitlements: tenunProPackageManifest.entitlements,
  );
}

void registerTenunProAdvancedCartesianCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.advancedCartesian,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProAdvancedPieRadialCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.advancedPieRadial,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProFinancialCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.financial,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProEnterpriseAnalyticsCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.enterpriseAnalytics,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProHierarchyFlowGraphCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.hierarchyFlowGraph,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProBusinessAiMlCharts({
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  registerTenunProManifestSection(
    TenunProEntitlement.businessAiMl,
    includeCore: includeCore,
    licensePolicy: licensePolicy,
  );
}

void registerTenunProManifestSection(
  TenunProEntitlement entitlement, {
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
}) {
  final section = tenunProPackageManifest.sectionForEntitlement(entitlement);

  registerTenunProBundles(
    [section.bundle],
    includeCore: includeCore,
    licensePolicy: licensePolicy,
    requiredEntitlements: [section.entitlement],
  );
}

void registerTenunProBundles(
  Iterable<RegistrationBundle> bundles, {
  bool includeCore = true,
  TenunProLicensePolicy licensePolicy = TenunProLicensePolicy.permissive,
  Iterable<TenunProEntitlement> requiredEntitlements =
      const <TenunProEntitlement>[],
}) {
  TenunProLicenseStore.validatePolicy(
    licensePolicy,
    requiredEntitlements: requiredEntitlements,
  );

  if (includeCore) {
    tenun.coreChartsBundle.register();
  }

  for (final bundle in bundles) {
    bundle.register();
  }
}
