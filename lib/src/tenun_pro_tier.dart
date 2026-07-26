import 'package:tenun_core/tenun_core.dart' as tenun;

import 'tenun_package_split_manifest.dart';

enum TenunChartLicenseTier { apacheCore, commercialPro }

extension TenunChartLicenseTierInfo on TenunChartLicenseTier {
  String get label {
    return switch (this) {
      TenunChartLicenseTier.apacheCore => 'Apache Core',
      TenunChartLicenseTier.commercialPro => 'Commercial Pro',
    };
  }

  bool get isCommercial => this == TenunChartLicenseTier.commercialPro;
}

/// Public chart tier metadata used by apps and showcase tooling.
class TenunChartTierEntry {
  const TenunChartTierEntry({
    required this.type,
    required this.typeString,
    required this.description,
    required this.tier,
    this.catalogSectionId,
    this.catalogSectionLabel,
    this.tags = const [],
  });

  final tenun.ChartType type;
  final String typeString;
  final String description;
  final TenunChartLicenseTier tier;
  final String? catalogSectionId;
  final String? catalogSectionLabel;
  final List<String> tags;

  bool get isCommercial => tier.isCommercial;

  Map<String, dynamic> toJson() => {
    'type': typeString,
    'description': description,
    'tier': tier.name,
    'tierLabel': tier.label,
    'isCommercial': isCommercial,
    if (catalogSectionId != null) 'catalogSectionId': catalogSectionId,
    if (catalogSectionLabel != null) 'catalogSectionLabel': catalogSectionLabel,
    if (tags.isNotEmpty) 'tags': List<String>.from(tags),
  };
}

/// Result of validating that core and pro chart ownerships stay separate.
class TenunPackageBoundaryAudit {
  const TenunPackageBoundaryAudit({
    required this.coreTypes,
    required this.proTypes,
    required this.issues,
    this.manifest,
  });

  final Set<tenun.ChartType> coreTypes;
  final Set<tenun.ChartType> proTypes;
  final List<String> issues;
  final TenunPackageBoundaryManifestSummary? manifest;

  bool get isClean => issues.isEmpty;

  Set<tenun.ChartType> get overlappingTypes {
    return coreTypes.intersection(proTypes);
  }

  Map<String, dynamic> toJson() => {
    'isClean': isClean,
    'coreCount': coreTypes.length,
    'proCount': proTypes.length,
    'overlappingTypes': [
      for (final type in overlappingTypes) tenun.chartTypeToString(type),
    ],
    'issues': List<String>.from(issues),
    if (manifest != null) 'manifest': manifest!.toJson(),
  };
}

Set<tenun.ChartType> get tenunApacheCoreChartTypes {
  return Set.unmodifiable(tenunPackageSplitManifest.apacheCoreTypes);
}

Set<tenun.ChartType> get tenunCommercialProChartTypes {
  return Set.unmodifiable(tenunPackageSplitManifest.commercialProTypes);
}

List<TenunChartTierEntry> get tenunChartTierEntries {
  return List.unmodifiable([
    for (final entry in tenunPackageSplitManifest.entries)
      TenunChartTierEntry(
        type: entry.type,
        typeString: entry.typeString,
        description: entry.description,
        tier: _tierForSplitRole(entry.role),
        catalogSectionId: entry.catalogSectionId,
        catalogSectionLabel: entry.catalogSectionLabel,
        tags: entry.tags,
      ),
  ]);
}

TenunChartTierEntry? tenunChartTierEntryForType(tenun.ChartType type) {
  final canonicalType = tenun.canonicalChartType(type);

  for (final entry in tenunChartTierEntries) {
    if (entry.type == canonicalType) {
      return entry;
    }
  }

  return null;
}

TenunChartLicenseTier? tenunChartLicenseTierForType(tenun.ChartType type) {
  return tenunChartTierEntryForType(type)?.tier;
}

List<TenunChartTierEntry> tenunChartTierEntriesForTier(
  TenunChartLicenseTier tier,
) {
  return List.unmodifiable([
    for (final entry in tenunChartTierEntries)
      if (entry.tier == tier) entry,
  ]);
}

bool isTenunApacheCoreChartType(tenun.ChartType type) {
  return tenunApacheCoreChartTypes.contains(tenun.canonicalChartType(type));
}

bool isTenunCommercialProChartType(tenun.ChartType type) {
  return tenunCommercialProChartTypes.contains(tenun.canonicalChartType(type));
}

TenunPackageBoundaryAudit auditTenunPackageBoundary() {
  final manifest = tenunPackageSplitManifest;

  return TenunPackageBoundaryAudit(
    coreTypes: Set.unmodifiable(manifest.apacheCoreTypes),
    proTypes: Set.unmodifiable(manifest.commercialProTypes),
    issues: List.unmodifiable([
      for (final issue in manifest.issues) issue.message,
    ]),
    manifest: manifest.boundarySummary,
  );
}

TenunChartLicenseTier _tierForSplitRole(TenunPackageSplitRole role) {
  return switch (role) {
    TenunPackageSplitRole.apacheCore => TenunChartLicenseTier.apacheCore,
    TenunPackageSplitRole.commercialPro => TenunChartLicenseTier.commercialPro,
  };
}
