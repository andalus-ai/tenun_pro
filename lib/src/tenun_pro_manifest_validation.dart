import 'package:tenun_core/core/chart_type.dart';

import 'tenun_pro_manifest.dart';

typedef TenunProManifestPathExists = bool Function(String path);

enum TenunProManifestValidationSeverity { warning, error }

class TenunProManifestValidationIssue {
  const TenunProManifestValidationIssue({
    required this.code,
    required this.message,
    required this.severity,
    this.sectionId,
    this.path,
    this.chartType,
  });

  final String code;
  final String message;
  final TenunProManifestValidationSeverity severity;
  final String? sectionId;
  final String? path;
  final ChartType? chartType;

  bool get isError => severity == TenunProManifestValidationSeverity.error;

  Map<String, dynamic> toJson() => {
    'code': code,
    'message': message,
    'severity': severity.name,
    if (sectionId != null) 'sectionId': sectionId,
    if (path != null) 'path': path,
    if (chartType != null) 'chartType': chartTypeToString(chartType!),
  };
}

class TenunProManifestValidationReport {
  const TenunProManifestValidationReport({required this.issues});

  final List<TenunProManifestValidationIssue> issues;

  List<TenunProManifestValidationIssue> get errors {
    return List.unmodifiable(issues.where((issue) => issue.isError));
  }

  List<TenunProManifestValidationIssue> get warnings {
    return List.unmodifiable(issues.where((issue) => !issue.isError));
  }

  bool get isValid => errors.isEmpty;

  bool get hasWarnings => warnings.isNotEmpty;

  Map<String, List<TenunProManifestValidationIssue>> get issuesBySection {
    final grouped = <String, List<TenunProManifestValidationIssue>>{};

    for (final issue in issues) {
      final sectionId = issue.sectionId ?? 'manifest';
      grouped.putIfAbsent(sectionId, () => []).add(issue);
    }

    return Map.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List.unmodifiable(entry.value),
    });
  }

  Map<String, dynamic> toJson() => {
    'isValid': isValid,
    'issueCount': issues.length,
    'errorCount': errors.length,
    'warningCount': warnings.length,
    'issues': [for (final issue in issues) issue.toJson()],
  };
}

extension TenunProPackageManifestValidation on TenunProPackageManifest {
  TenunProManifestValidationReport validate({
    TenunProManifestPathExists? pathExists,
  }) {
    return validateTenunProPackageManifest(this, pathExists: pathExists);
  }
}

TenunProManifestValidationReport validateTenunProPackageManifest(
  TenunProPackageManifest manifest, {
  TenunProManifestPathExists? pathExists,
}) {
  final issues = <TenunProManifestValidationIssue>[];
  final sectionIds = <String, TenunProManifestSection>{};
  final entitlements = <TenunProEntitlement, TenunProManifestSection>{};
  final chartTypes = <ChartType, TenunProManifestSection>{};

  void addIssue({
    required String code,
    required String message,
    required TenunProManifestValidationSeverity severity,
    String? sectionId,
    String? path,
    ChartType? chartType,
  }) {
    issues.add(
      TenunProManifestValidationIssue(
        code: code,
        message: message,
        severity: severity,
        sectionId: sectionId,
        path: path,
        chartType: chartType,
      ),
    );
  }

  if (manifest.sections.isEmpty) {
    addIssue(
      code: 'empty_manifest',
      message: 'Tenun Pro manifest must contain at least one section.',
      severity: TenunProManifestValidationSeverity.error,
    );
  }

  for (final section in manifest.sections) {
    _validateManifestSection(
      section,
      pathExists: pathExists,
      addIssue: addIssue,
    );

    final previousSection = sectionIds[section.id];
    if (previousSection != null) {
      addIssue(
        code: 'duplicate_section_id',
        message:
            'Section id "${section.id}" is used by both '
            '"${previousSection.label}" and "${section.label}".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
      );
    } else {
      sectionIds[section.id] = section;
    }

    final previousEntitlement = entitlements[section.entitlement];
    if (previousEntitlement != null) {
      addIssue(
        code: 'duplicate_entitlement',
        message:
            'Entitlement "${section.entitlement.name}" is used by both '
            '"${previousEntitlement.label}" and "${section.label}".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
      );
    } else {
      entitlements[section.entitlement] = section;
    }

    for (final type in section.chartTypes) {
      final canonicalType = canonicalChartType(type);
      final previousSection = chartTypes[canonicalType];
      if (previousSection != null) {
        addIssue(
          code: 'duplicate_chart_type',
          message:
              'Chart type "${chartTypeToString(canonicalType)}" is assigned '
              'to both "${previousSection.label}" and "${section.label}".',
          severity: TenunProManifestValidationSeverity.error,
          sectionId: section.id,
          chartType: canonicalType,
        );
      } else {
        chartTypes[canonicalType] = section;
      }
    }
  }

  return TenunProManifestValidationReport(issues: List.unmodifiable(issues));
}

typedef _AddTenunProManifestIssue =
    void Function({
      required String code,
      required String message,
      required TenunProManifestValidationSeverity severity,
      String? sectionId,
      String? path,
      ChartType? chartType,
    });

void _validateManifestSection(
  TenunProManifestSection section, {
  required TenunProManifestPathExists? pathExists,
  required _AddTenunProManifestIssue addIssue,
}) {
  if (section.bundleName.trim().isEmpty) {
    addIssue(
      code: 'empty_bundle_name',
      message: 'Manifest section "${section.id}" must declare a bundle name.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
  }

  final hasValidPublicEntrypoint =
      section.publicEntrypoint.startsWith('package:tenun_pro/') &&
      section.publicEntrypoint.endsWith('.dart');
  if (!hasValidPublicEntrypoint) {
    addIssue(
      code: 'invalid_public_entrypoint',
      message:
          'Public entrypoint must use a package:tenun_pro/*.dart URI for '
          '"${section.label}".',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
  } else {
    if (section.usesUmbrellaEntrypoint) {
      addIssue(
        code: 'umbrella_public_entrypoint',
        message:
            'Manifest section "${section.label}" must expose a focused Pro '
            'entrypoint instead of the umbrella tenun_pro.dart entrypoint.',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
        path: section.publicEntrypointPath,
      );
    }

    _validateSinglePath(
      section,
      path: section.publicEntrypointPath,
      kind: 'public_entrypoint',
      expectedPrefix: 'tenun_pro/lib/',
      requireExists: pathExists,
      addIssue: addIssue,
    );
  }

  if (section.migrationPhase < 1) {
    addIssue(
      code: 'invalid_migration_phase',
      message: 'Migration phase must be a positive number.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
  }

  _validatePathList(
    section,
    paths: section.sourcePaths,
    kind: 'source',
    expectedPrefix: section.migratedSourcePaths.isNotEmpty
        ? 'tenun/'
        : '${section.currentImplementationPackage.packageName}/',
    pathExists: pathExists,
    addIssue: addIssue,
  );

  _validatePathList(
    section,
    paths: section.currentSourcePaths,
    kind: 'current_source',
    expectedPrefix: '${section.currentImplementationPackage.packageName}/',
    pathExists: pathExists,
    addIssue: addIssue,
  );

  _validatePathList(
    section,
    paths: section.targetPaths,
    kind: 'target',
    expectedPrefix: '${section.targetImplementationPackage.packageName}/',
    pathExists: null,
    addIssue: addIssue,
  );

  if (section.sharedCoreDependencyPaths.isNotEmpty) {
    _validatePathList(
      section,
      paths: section.sharedCoreDependencyPaths,
      kind: 'shared_core_dependency',
      expectedPrefix: 'tenun/',
      pathExists: pathExists,
      addIssue: addIssue,
    );

    for (final path in section.sharedCoreDependencyPaths) {
      if (section.sourcePaths.contains(path)) {
        addIssue(
          code: 'shared_core_dependency_also_source',
          message:
              'Shared core dependency "$path" should not also be listed in '
              'sourcePaths for "${section.label}".',
          severity: TenunProManifestValidationSeverity.error,
          sectionId: section.id,
          path: path,
        );
      }
    }
  }

  if (section.migratedSourcePaths.isNotEmpty) {
    _validatePathList(
      section,
      paths: section.migratedSourcePaths,
      kind: 'migrated_source',
      expectedPrefix: 'tenun/',
      pathExists: pathExists,
      addIssue: addIssue,
    );

    for (final path in section.migratedSourcePaths) {
      if (!section.sourcePaths.contains(path)) {
        addIssue(
          code: 'migrated_source_not_in_sources',
          message:
              'Migrated source path "$path" should be listed in sourcePaths '
              'for "${section.label}".',
          severity: TenunProManifestValidationSeverity.error,
          sectionId: section.id,
          path: path,
        );
      }

      if (section.sharedCoreDependencyPaths.contains(path)) {
        addIssue(
          code: 'migrated_source_is_shared_core_dependency',
          message:
              'Migrated source path "$path" should not also be listed as a '
              'shared core dependency for "${section.label}".',
          severity: TenunProManifestValidationSeverity.error,
          sectionId: section.id,
          path: path,
        );
      }
    }
  }

  if (section.migratedImplementationPaths.isNotEmpty) {
    _validatePathList(
      section,
      paths: section.migratedImplementationPaths,
      kind: 'migrated_implementation',
      expectedPrefix: '${section.targetImplementationPackage.packageName}/',
      pathExists: pathExists,
      addIssue: addIssue,
    );

    for (final path in section.migratedImplementationPaths) {
      if (!section.targetPaths.contains(path)) {
        addIssue(
          code: 'migrated_implementation_not_in_targets',
          message:
              'Migrated implementation path "$path" should be listed in '
              'targetPaths for "${section.label}".',
          severity: TenunProManifestValidationSeverity.error,
          sectionId: section.id,
          path: path,
        );
      }
    }
  }

  final publicApiAdapterPath = section.publicApiAdapterPath;
  if (publicApiAdapterPath != null) {
    _validateSinglePath(
      section,
      path: publicApiAdapterPath,
      kind: 'public_api_adapter',
      expectedPrefix: '${section.currentPublicApiPackage.packageName}/',
      requireExists: pathExists,
      addIssue: addIssue,
    );

    if (!section.targetPaths.contains(publicApiAdapterPath)) {
      addIssue(
        code: 'public_api_adapter_not_in_targets',
        message:
            'Public API adapter "$publicApiAdapterPath" should be listed in '
            'targetPaths for "${section.label}".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
        path: publicApiAdapterPath,
      );
    }
  }

  if (section.isRegistrationInPro) {
    final registryPaths = section.targetPaths.where(
      (path) => path.startsWith('tenun_pro/lib/src/registry/'),
    );

    if (registryPaths.isEmpty) {
      addIssue(
        code: 'missing_pro_registry_target',
        message:
            'Pro-owned registrations for "${section.label}" must declare a '
            'tenun_pro registry target path.',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
      );
    }

    for (final path in registryPaths) {
      _validateSinglePath(
        section,
        path: path,
        kind: 'registration_adapter',
        expectedPrefix: 'tenun_pro/',
        requireExists: pathExists,
        addIssue: addIssue,
      );
    }
  }

  final registrationTypes = <ChartType>{};
  for (final registration in section.registrations) {
    final canonicalType = canonicalChartType(registration.type);
    if (!registrationTypes.add(canonicalType)) {
      addIssue(
        code: 'duplicate_section_registration',
        message:
            'Chart type "${chartTypeToString(canonicalType)}" is registered '
            'more than once in "${section.label}".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
        chartType: canonicalType,
      );
    }

    final expectedTypeString = chartTypeToString(canonicalType);
    if (normalizeChartTypeKey(registration.typeString) !=
        normalizeChartTypeKey(expectedTypeString)) {
      addIssue(
        code: 'registration_type_string_mismatch',
        message:
            'Registration "${registration.typeString}" should resolve to '
            'canonical type string "$expectedTypeString".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
        chartType: canonicalType,
      );
    }
  }

  if (registrationTypes.isEmpty) {
    addIssue(
      code: 'empty_section_registrations',
      message: 'Manifest section "${section.label}" must expose registrations.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
  }

  final sectionChartTypes = {
    for (final type in section.chartTypes) canonicalChartType(type),
  };
  if (!_setsEqual(registrationTypes, sectionChartTypes)) {
    addIssue(
      code: 'section_chart_type_mismatch',
      message:
          'Catalog chart types and registration chart types must match for '
          '"${section.label}".',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
  }
}

void _validatePathList(
  TenunProManifestSection section, {
  required List<String> paths,
  required String kind,
  required String expectedPrefix,
  required TenunProManifestPathExists? pathExists,
  required _AddTenunProManifestIssue addIssue,
}) {
  if (paths.isEmpty) {
    addIssue(
      code: 'empty_${kind}_paths',
      message: 'Manifest section "${section.label}" must declare $kind paths.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
    return;
  }

  final seen = <String>{};
  for (final path in paths) {
    if (!seen.add(path)) {
      addIssue(
        code: 'duplicate_${kind}_path',
        message: 'Duplicate $kind path "$path" in "${section.label}".',
        severity: TenunProManifestValidationSeverity.error,
        sectionId: section.id,
        path: path,
      );
    }

    _validateSinglePath(
      section,
      path: path,
      kind: kind,
      expectedPrefix: expectedPrefix,
      requireExists: pathExists,
      addIssue: addIssue,
    );
  }
}

void _validateSinglePath(
  TenunProManifestSection section, {
  required String path,
  required String kind,
  required String expectedPrefix,
  required TenunProManifestPathExists? requireExists,
  required _AddTenunProManifestIssue addIssue,
}) {
  if (path.trim().isEmpty) {
    addIssue(
      code: 'empty_${kind}_path',
      message: 'Manifest section "${section.label}" contains an empty path.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
    );
    return;
  }

  if (path.startsWith('/') || path.contains('\\')) {
    addIssue(
      code: 'invalid_${kind}_path',
      message:
          'Manifest path "$path" must be a relative package path using '
          'forward slashes.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
      path: path,
    );
  }

  if (!path.startsWith(expectedPrefix)) {
    addIssue(
      code: 'unexpected_${kind}_package',
      message:
          'Manifest path "$path" should start with "$expectedPrefix" for '
          '"${section.label}".',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
      path: path,
    );
  }

  if (requireExists != null && !requireExists(path)) {
    addIssue(
      code: 'missing_${kind}_path',
      message: 'Manifest path "$path" does not exist.',
      severity: TenunProManifestValidationSeverity.error,
      sectionId: section.id,
      path: path,
    );
  }
}

bool _setsEqual<T>(Set<T> left, Set<T> right) {
  if (left.length != right.length) {
    return false;
  }

  return left.containsAll(right);
}
