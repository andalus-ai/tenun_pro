import 'package:tenun/registry/bundle_core.dart';
import 'package:tenun_core/tenun_core.dart' as tenun;

import 'tenun_pro_manifest.dart';

enum TenunPackageSplitRole { apacheCore, commercialPro }

extension TenunPackageSplitRoleInfo on TenunPackageSplitRole {
  String get packageName {
    return switch (this) {
      TenunPackageSplitRole.apacheCore => 'tenun',
      TenunPackageSplitRole.commercialPro => 'tenun_pro',
    };
  }

  String get label {
    return switch (this) {
      TenunPackageSplitRole.apacheCore => 'Apache Core',
      TenunPackageSplitRole.commercialPro => 'Commercial Pro',
    };
  }

  bool get isCommercial => this == TenunPackageSplitRole.commercialPro;
}

/// Describes one chart registration and which package tier owns it.
class TenunPackageSplitManifestEntry {
  const TenunPackageSplitManifestEntry({
    required this.type,
    required this.typeString,
    required this.description,
    required this.role,
    this.catalogSectionId,
    this.catalogSectionLabel,
    this.tags = const [],
  });

  final tenun.ChartType type;
  final String typeString;
  final String description;
  final TenunPackageSplitRole role;
  final String? catalogSectionId;
  final String? catalogSectionLabel;
  final List<String> tags;

  String get packageName => role.packageName;

  bool get isCommercial => role.isCommercial;

  Map<String, dynamic> toJson() => {
    'type': typeString,
    'description': description,
    'role': role.name,
    'roleLabel': role.label,
    'packageName': packageName,
    'isCommercial': isCommercial,
    if (catalogSectionId != null) 'catalogSectionId': catalogSectionId,
    if (catalogSectionLabel != null) 'catalogSectionLabel': catalogSectionLabel,
    if (tags.isNotEmpty) 'tags': List<String>.from(tags),
  };
}

/// Reports a package-boundary issue found in the core/pro chart manifest.
class TenunPackageSplitManifestIssue {
  const TenunPackageSplitManifestIssue({
    required this.code,
    required this.message,
    this.sectionId,
    this.chartType,
  });

  final String code;
  final String message;
  final String? sectionId;
  final tenun.ChartType? chartType;

  Map<String, dynamic> toJson() => {
    'code': code,
    'message': message,
    if (sectionId != null) 'sectionId': sectionId,
    if (chartType != null) 'chartType': tenun.chartTypeToString(chartType!),
  };
}

/// Summarizes one Commercial Pro catalog section for boundary tooling.
class TenunPackageBoundarySectionSummary {
  const TenunPackageBoundarySectionSummary({
    required this.id,
    required this.label,
    required this.entitlement,
    required this.chartCount,
    required this.chartTypes,
  });

  final String id;
  final String label;
  final String entitlement;
  final int chartCount;
  final List<String> chartTypes;

  factory TenunPackageBoundarySectionSummary.fromJson(
    Map<String, dynamic> json,
  ) {
    return TenunPackageBoundarySectionSummary(
      id: _jsonString(json['id']),
      label: _jsonString(json['label']),
      entitlement: _jsonString(json['entitlement']),
      chartCount: _jsonInt(json['chartCount']),
      chartTypes: _jsonStringList(json['chartTypes']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'entitlement': entitlement,
    'chartCount': chartCount,
    'chartTypes': List<String>.from(chartTypes),
  };
}

/// Typed JSON-friendly summary of the Apache Core and Commercial Pro split.
class TenunPackageBoundaryManifestSummary {
  const TenunPackageBoundaryManifestSummary({
    required this.apacheCorePackage,
    required this.commercialProPackage,
    required this.apacheCoreCount,
    required this.commercialProCount,
    required this.commercialProSectionIds,
    required this.commercialProSections,
  });

  final String apacheCorePackage;
  final String commercialProPackage;
  final int apacheCoreCount;
  final int commercialProCount;
  final List<String> commercialProSectionIds;
  final List<TenunPackageBoundarySectionSummary> commercialProSections;

  factory TenunPackageBoundaryManifestSummary.fromJson(
    Map<String, dynamic> json,
  ) {
    final sections = _jsonSectionSummaries(json['commercialProSections']);
    final sectionIds = _jsonStringList(json['commercialProSectionIds']);

    return TenunPackageBoundaryManifestSummary(
      apacheCorePackage: _jsonString(json['apacheCorePackage']),
      commercialProPackage: _jsonString(json['commercialProPackage']),
      apacheCoreCount: _jsonInt(json['apacheCoreCount']),
      commercialProCount: _jsonInt(json['commercialProCount']),
      commercialProSectionIds: sectionIds.isNotEmpty
          ? sectionIds
          : [for (final section in sections) section.id],
      commercialProSections: sections,
    );
  }

  Map<String, dynamic> toJson() => {
    'apacheCorePackage': apacheCorePackage,
    'commercialProPackage': commercialProPackage,
    'apacheCoreCount': apacheCoreCount,
    'commercialProCount': commercialProCount,
    'commercialProSectionIds': List<String>.from(commercialProSectionIds),
    'commercialProSections': [
      for (final section in commercialProSections) section.toJson(),
    ],
  };
}

/// Owns the authoritative chart ownership manifest for the package split.
class TenunPackageSplitManifest {
  const TenunPackageSplitManifest({
    required this.apacheCoreBundle,
    required this.commercialProManifest,
  });

  final tenun.RegistrationBundle apacheCoreBundle;
  final TenunProPackageManifest commercialProManifest;

  String get apacheCorePackageName =>
      TenunPackageSplitRole.apacheCore.packageName;

  String get commercialProPackageName =>
      TenunPackageSplitRole.commercialPro.packageName;

  List<TenunPackageSplitManifestEntry> get apacheCoreEntries {
    final seen = <tenun.ChartType>{};
    final entries = <TenunPackageSplitManifestEntry>[];

    for (final registration in apacheCoreBundle.registrations) {
      final type = tenun.canonicalChartType(registration.type);
      if (!seen.add(type)) {
        continue;
      }

      entries.add(
        TenunPackageSplitManifestEntry(
          type: type,
          typeString: registration.typeString,
          description: registration.description,
          role: TenunPackageSplitRole.apacheCore,
          tags: registration.tags,
        ),
      );
    }

    return List.unmodifiable(entries);
  }

  List<TenunPackageSplitManifestEntry> get commercialProEntries {
    final seen = <tenun.ChartType>{};
    final entries = <TenunPackageSplitManifestEntry>[];

    for (final manifestSection in commercialProManifest.sections) {
      final catalogSection = manifestSection.catalogSection;
      for (final registration in manifestSection.registrations) {
        final type = tenun.canonicalChartType(registration.type);
        if (!seen.add(type)) {
          continue;
        }

        entries.add(
          TenunPackageSplitManifestEntry(
            type: type,
            typeString: registration.typeString,
            description: registration.description,
            role: TenunPackageSplitRole.commercialPro,
            catalogSectionId: catalogSection.id,
            catalogSectionLabel: catalogSection.label,
            tags: registration.tags,
          ),
        );
      }
    }

    return List.unmodifiable(entries);
  }

  List<TenunPackageSplitManifestEntry> get entries {
    return List.unmodifiable([...apacheCoreEntries, ...commercialProEntries]);
  }

  Set<tenun.ChartType> get apacheCoreTypes {
    return {
      for (final entry in apacheCoreEntries)
        tenun.canonicalChartType(entry.type),
    };
  }

  Set<tenun.ChartType> get commercialProTypes {
    return {
      for (final entry in commercialProEntries)
        tenun.canonicalChartType(entry.type),
    };
  }

  Set<tenun.ChartType> get overlappingTypes {
    return apacheCoreTypes.intersection(commercialProTypes);
  }

  bool get isClean => issues.isEmpty;

  TenunPackageSplitManifestEntry? entryForType(tenun.ChartType type) {
    final canonicalType = tenun.canonicalChartType(type);

    for (final entry in entries) {
      if (entry.type == canonicalType) {
        return entry;
      }
    }

    return null;
  }

  List<TenunPackageSplitManifestEntry> entriesForRole(
    TenunPackageSplitRole role,
  ) {
    return List.unmodifiable([
      for (final entry in entries)
        if (entry.role == role) entry,
    ]);
  }

  List<TenunPackageSplitManifestIssue> get issues {
    final issues = <TenunPackageSplitManifestIssue>[];
    final sectionIds = <String>{};
    final rawCoreTypes = <tenun.ChartType>[];
    final rawProTypes = <tenun.ChartType>[];

    if (apacheCoreBundle.registrations.isEmpty) {
      issues.add(
        const TenunPackageSplitManifestIssue(
          code: 'empty_apache_core_bundle',
          message: 'Apache core bundle has no chart registrations.',
        ),
      );
    }

    for (final registration in apacheCoreBundle.registrations) {
      final type = tenun.canonicalChartType(registration.type);
      rawCoreTypes.add(type);

      if (registration.tags.contains('pro') ||
          registration.tags.contains('commercial')) {
        issues.add(
          TenunPackageSplitManifestIssue(
            code: 'commercial_tag_on_core_chart',
            message:
                'Apache core chart ${tenun.chartTypeToString(type)} carries '
                'a commercial/pro tag.',
            chartType: type,
          ),
        );
      }
    }

    for (final manifestSection in commercialProManifest.sections) {
      final section = manifestSection.catalogSection;
      if (section.id.trim().isEmpty) {
        issues.add(
          const TenunPackageSplitManifestIssue(
            code: 'empty_pro_section_id',
            message: 'Pro catalog section has an empty id.',
          ),
        );
      }

      if (!sectionIds.add(section.id)) {
        issues.add(
          TenunPackageSplitManifestIssue(
            code: 'duplicate_pro_section_id',
            message: 'Duplicate pro catalog section id: ${section.id}.',
            sectionId: section.id,
          ),
        );
      }

      if (manifestSection.registrations.isEmpty) {
        issues.add(
          TenunPackageSplitManifestIssue(
            code: 'empty_pro_section',
            message: 'Pro catalog section ${section.id} has no registrations.',
            sectionId: section.id,
          ),
        );
      }

      for (final registration in manifestSection.registrations) {
        final type = tenun.canonicalChartType(registration.type);
        rawProTypes.add(type);

        if (apacheCoreTypes.contains(type)) {
          issues.add(
            TenunPackageSplitManifestIssue(
              code: 'overlapping_chart_type',
              message:
                  'Chart ${tenun.chartTypeToString(type)} is present in both '
                  'Apache core and Commercial Pro.',
              sectionId: section.id,
              chartType: type,
            ),
          );
        }

        if (registration.tags.contains('core')) {
          issues.add(
            TenunPackageSplitManifestIssue(
              code: 'core_tag_on_commercial_chart',
              message:
                  'Commercial chart ${tenun.chartTypeToString(type)} carries '
                  'a core tag in section ${section.id}.',
              sectionId: section.id,
              chartType: type,
            ),
          );
        }
      }
    }

    for (final type in _duplicateTypes(rawCoreTypes)) {
      issues.add(
        TenunPackageSplitManifestIssue(
          code: 'duplicate_apache_core_chart_type',
          message:
              'Apache core chart ${tenun.chartTypeToString(type)} appears '
              'multiple times in the core bundle.',
          chartType: type,
        ),
      );
    }

    for (final type in _duplicateTypes(rawProTypes)) {
      issues.add(
        TenunPackageSplitManifestIssue(
          code: 'duplicate_commercial_pro_chart_type',
          message:
              'Commercial chart ${tenun.chartTypeToString(type)} appears in '
              'multiple pro catalog sections.',
          chartType: type,
        ),
      );
    }

    for (final type in commercialProTypes) {
      if (commercialProManifest.sectionForType(type) == null) {
        issues.add(
          TenunPackageSplitManifestIssue(
            code: 'missing_commercial_pro_section_lookup',
            message:
                'Commercial chart ${tenun.chartTypeToString(type)} has no '
                'catalog section lookup.',
            chartType: type,
          ),
        );
      }
    }

    return List.unmodifiable(issues);
  }

  TenunPackageBoundaryManifestSummary get boundarySummary {
    return TenunPackageBoundaryManifestSummary(
      apacheCorePackage: apacheCorePackageName,
      commercialProPackage: commercialProPackageName,
      apacheCoreCount: apacheCoreTypes.length,
      commercialProCount: commercialProTypes.length,
      commercialProSectionIds: [
        for (final section in commercialProManifest.sections) section.id,
      ],
      commercialProSections: [
        for (final section in commercialProManifest.sections)
          TenunPackageBoundarySectionSummary(
            id: section.id,
            label: section.label,
            entitlement: section.entitlement.name,
            chartCount: section.chartTypes.length,
            chartTypes: _chartTypeStrings(section.chartTypes),
          ),
      ],
    );
  }

  Map<String, dynamic> get summaryJson => boundarySummary.toJson();

  Map<String, dynamic> toJson() => {
    ...summaryJson,
    'isClean': isClean,
    'overlappingTypes': [
      for (final type in overlappingTypes) tenun.chartTypeToString(type),
    ],
    'apacheCoreEntries': [
      for (final entry in apacheCoreEntries) entry.toJson(),
    ],
    'commercialProEntries': [
      for (final entry in commercialProEntries) entry.toJson(),
    ],
    'issues': [for (final issue in issues) issue.toJson()],
  };
}

Set<tenun.ChartType> _duplicateTypes(Iterable<tenun.ChartType> types) {
  final seen = <tenun.ChartType>{};
  final duplicates = <tenun.ChartType>{};

  for (final type in types) {
    if (!seen.add(type)) {
      duplicates.add(type);
    }
  }

  return duplicates;
}

List<String> _chartTypeStrings(Iterable<tenun.ChartType> types) {
  final out = [for (final type in types) tenun.chartTypeToString(type)]..sort();
  return List.unmodifiable(out);
}

String _jsonString(Object? raw) {
  if (raw == null) {
    return '';
  }

  return raw.toString().trim();
}

int _jsonInt(Object? raw) {
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.toInt();
  }
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}

List<String> _jsonStringList(Object? raw) {
  if (raw is! Iterable) {
    return const <String>[];
  }

  final out = <String>[];
  final seen = <String>{};

  for (final item in raw) {
    final value = _jsonString(item);
    if (value.isEmpty || !seen.add(value)) {
      continue;
    }
    out.add(value);
  }

  return List.unmodifiable(out);
}

List<TenunPackageBoundarySectionSummary> _jsonSectionSummaries(Object? raw) {
  if (raw is! Iterable) {
    return const <TenunPackageBoundarySectionSummary>[];
  }

  return List.unmodifiable([
    for (final item in raw)
      if (item is Map)
        TenunPackageBoundarySectionSummary.fromJson(
          Map<String, dynamic>.from(item),
        ),
  ]);
}

final tenunPackageSplitManifest = TenunPackageSplitManifest(
  apacheCoreBundle: coreChartsBundle,
  commercialProManifest: tenunProPackageManifest,
);
