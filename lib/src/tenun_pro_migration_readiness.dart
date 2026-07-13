import 'tenun_pro_manifest.dart';

typedef TenunProSourceResiduePathExists = bool Function(String path);

enum TenunProSourceMigrationLayer { publicApi, registration, implementation }

extension TenunProSourceMigrationLayerInfo on TenunProSourceMigrationLayer {
  String get id {
    return switch (this) {
      TenunProSourceMigrationLayer.publicApi => 'public-api',
      TenunProSourceMigrationLayer.registration => 'registration',
      TenunProSourceMigrationLayer.implementation => 'implementation',
    };
  }

  String get label {
    return switch (this) {
      TenunProSourceMigrationLayer.publicApi => 'Public API',
      TenunProSourceMigrationLayer.registration => 'Registration',
      TenunProSourceMigrationLayer.implementation => 'Implementation',
    };
  }
}

class TenunProSourceMigrationLayerStatus {
  const TenunProSourceMigrationLayerStatus({
    required this.layer,
    required this.completedSections,
    required this.pendingSections,
  });

  final TenunProSourceMigrationLayer layer;
  final List<TenunProManifestSection> completedSections;
  final List<TenunProManifestSection> pendingSections;

  bool get isComplete => pendingSections.isEmpty;

  int get completedCount => completedSections.length;

  int get pendingCount => pendingSections.length;

  int get totalCount => completedCount + pendingCount;

  double get fractionComplete {
    if (totalCount == 0) {
      return 1;
    }

    return completedCount / totalCount;
  }

  List<String> get completedSectionIds {
    return List.unmodifiable([
      for (final section in completedSections) section.id,
    ]);
  }

  List<String> get pendingSectionIds {
    return List.unmodifiable([
      for (final section in pendingSections) section.id,
    ]);
  }

  Map<String, dynamic> toJson() => {
    'layer': layer.id,
    'label': layer.label,
    'isComplete': isComplete,
    'completedCount': completedCount,
    'pendingCount': pendingCount,
    'totalCount': totalCount,
    'fractionComplete': fractionComplete,
    'completedSectionIds': completedSectionIds,
    'pendingSectionIds': pendingSectionIds,
  };
}

class TenunProSourceMigrationReadinessReport {
  const TenunProSourceMigrationReadinessReport({required this.audit});

  final TenunProSourceSplitAudit audit;

  List<TenunProSourceMigrationLayerStatus> get layerStatuses {
    return List.unmodifiable([
      TenunProSourceMigrationLayerStatus(
        layer: TenunProSourceMigrationLayer.publicApi,
        completedSections: audit.migratedPublicApiSections,
        pendingSections: audit.pendingPublicApiSections,
      ),
      TenunProSourceMigrationLayerStatus(
        layer: TenunProSourceMigrationLayer.registration,
        completedSections: audit.migratedRegistrationSections,
        pendingSections: audit.pendingRegistrationSections,
      ),
      TenunProSourceMigrationLayerStatus(
        layer: TenunProSourceMigrationLayer.implementation,
        completedSections: audit.migratedSections,
        pendingSections: audit.pendingSections,
      ),
    ]);
  }

  bool get areAdaptersComplete {
    return audit.isPublicApiFullyMigrated && audit.isRegistrationFullyMigrated;
  }

  bool get isImplementationReady {
    return areAdaptersComplete && !audit.isFullyMigrated;
  }

  bool get isComplete => audit.isFullyMigrated;

  TenunProSourceMigrationBatch? get nextImplementationBatch {
    return audit.nextBatch;
  }

  TenunProManifestSection? get nextImplementationSection {
    return audit.nextSection;
  }

  String get summary {
    if (isComplete) {
      return 'All Tenun Pro sections are physically migrated.';
    }

    if (isImplementationReady) {
      final next = nextImplementationSection;
      if (next == null) {
        return 'Adapter layers are complete; no implementation batch is available.';
      }

      return 'Adapter layers are complete; next implementation move is ${next.label}.';
    }

    return 'Finish Pro public API and registration adapters before moving implementations.';
  }

  List<String> get recommendedNextSourcePaths {
    return nextImplementationBatch?.pendingSourcePaths ?? const <String>[];
  }

  List<String> get recommendedNextTargetPaths {
    return nextImplementationBatch?.targetPaths ?? const <String>[];
  }

  List<String> get recommendedNextSharedCoreDependencyPaths {
    return nextImplementationBatch?.sharedCoreDependencyPaths ??
        const <String>[];
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'areAdaptersComplete': areAdaptersComplete,
    'isImplementationReady': isImplementationReady,
    'isComplete': isComplete,
    'nextImplementationSectionId': nextImplementationSection?.id,
    'nextImplementationBatch': nextImplementationBatch?.toJson(),
    'recommendedNextSourcePaths': recommendedNextSourcePaths,
    'recommendedNextTargetPaths': recommendedNextTargetPaths,
    'recommendedNextSharedCoreDependencyPaths':
        recommendedNextSharedCoreDependencyPaths,
    'layerStatuses': [for (final layer in layerStatuses) layer.toJson()],
  };
}

/// A legacy `tenun/lib` source path that still exists after its Pro section has
/// been marked as physically migrated.
class TenunProSourceResidueEntry {
  const TenunProSourceResidueEntry({
    required this.sectionId,
    required this.sectionLabel,
    required this.path,
  });

  final String sectionId;
  final String sectionLabel;
  final String path;

  Map<String, dynamic> toJson() => {
    'sectionId': sectionId,
    'sectionLabel': sectionLabel,
    'path': path,
  };
}

/// Non-blocking cleanup inventory for old `tenun/lib` source paths that still
/// mirror Pro-owned implementations.
class TenunProSourceResidueReport {
  const TenunProSourceResidueReport({required this.entries});

  final List<TenunProSourceResidueEntry> entries;

  bool get hasResidue => entries.isNotEmpty;

  int get residueCount => entries.length;

  List<String> get sectionIds {
    final seen = <String>{};
    return List.unmodifiable([
      for (final entry in entries)
        if (seen.add(entry.sectionId)) entry.sectionId,
    ]);
  }

  List<String> get cleanupSourcePaths {
    return List.unmodifiable([for (final entry in entries) entry.path]);
  }

  Map<String, List<String>> get cleanupPathsBySection {
    final grouped = <String, List<String>>{};

    for (final entry in entries) {
      grouped.putIfAbsent(entry.sectionId, () => []).add(entry.path);
    }

    return Map<String, List<String>>.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List<String>.unmodifiable(entry.value),
    });
  }

  Map<String, dynamic> toJson() => {
    'hasResidue': hasResidue,
    'residueCount': residueCount,
    'sectionIds': sectionIds,
    'cleanupSourcePaths': cleanupSourcePaths,
    'cleanupPathsBySection': cleanupPathsBySection,
    'entries': [for (final entry in entries) entry.toJson()],
  };
}

extension TenunProSourceSplitAuditReadiness on TenunProSourceSplitAudit {
  TenunProSourceMigrationReadinessReport get readinessReport {
    return TenunProSourceMigrationReadinessReport(audit: this);
  }
}

TenunProSourceMigrationReadinessReport auditTenunProMigrationReadiness({
  TenunProPackageManifest? manifest,
}) {
  return TenunProSourceMigrationReadinessReport(
    audit: TenunProSourceSplitAudit(
      manifest: manifest ?? tenunProPackageManifest,
    ),
  );
}

TenunProSourceResidueReport auditTenunProSourceResidue({
  TenunProPackageManifest? manifest,
  TenunProSourceResiduePathExists? pathExists,
}) {
  final resolvedManifest = manifest ?? tenunProPackageManifest;
  final exists = pathExists ?? (_) => false;
  final entries = <TenunProSourceResidueEntry>[];

  for (final section in resolvedManifest.sections) {
    if (section.needsSourceMigration) {
      continue;
    }

    for (final path in section.sourcePaths) {
      if (!path.startsWith('tenun/lib/')) {
        continue;
      }

      if (!exists(path)) {
        continue;
      }

      entries.add(
        TenunProSourceResidueEntry(
          sectionId: section.id,
          sectionLabel: section.label,
          path: path,
        ),
      );
    }
  }

  entries.sort((a, b) {
    final sectionCompare = a.sectionId.compareTo(b.sectionId);
    if (sectionCompare != 0) {
      return sectionCompare;
    }
    return a.path.compareTo(b.path);
  });

  return TenunProSourceResidueReport(entries: List.unmodifiable(entries));
}
