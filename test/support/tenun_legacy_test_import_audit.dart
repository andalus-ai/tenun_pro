import 'dart:io';

import 'package:tenun_pro/tenun_pro.dart';

/// Describes one Tenun test/example file that still imports the legacy barrel.
class TenunLegacyBarrelImportFile {
  const TenunLegacyBarrelImportFile({
    required this.relativePath,
    required this.matchedProTypeStrings,
  });

  final String relativePath;
  final List<String> matchedProTypeStrings;

  bool get appearsProOwned => matchedProTypeStrings.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'relativePath': relativePath,
    'appearsProOwned': appearsProOwned,
    if (matchedProTypeStrings.isNotEmpty)
      'matchedProTypeStrings': List<String>.from(matchedProTypeStrings),
  };
}

/// Summarizes legacy `package:tenun_core/tenun_core.dart` usage in Tenun tests/examples.
class TenunLegacyTestImportAudit {
  const TenunLegacyTestImportAudit({
    required this.legacyBarrelFiles,
    required this.migratedFilesStillUsingLegacyBarrel,
  });

  final List<TenunLegacyBarrelImportFile> legacyBarrelFiles;
  final List<String> migratedFilesStillUsingLegacyBarrel;

  List<TenunLegacyBarrelImportFile> get proOwnedLegacyBarrelFiles {
    return List.unmodifiable([
      for (final file in legacyBarrelFiles)
        if (file.appearsProOwned) file,
    ]);
  }

  List<TenunLegacyBarrelImportFile> get coreOrSharedLegacyBarrelFiles {
    return List.unmodifiable([
      for (final file in legacyBarrelFiles)
        if (!file.appearsProOwned) file,
    ]);
  }

  int get legacyBarrelCount => legacyBarrelFiles.length;

  int get proOwnedLegacyBarrelCount => proOwnedLegacyBarrelFiles.length;

  bool get migratedFilesAreClean => migratedFilesStillUsingLegacyBarrel.isEmpty;

  String get summary {
    return '$legacyBarrelCount legacy barrel imports remain; '
        '$proOwnedLegacyBarrelCount appear to be Pro-owned tests.';
  }

  Map<String, dynamic> toJson() => {
    'summary': summary,
    'legacyBarrelCount': legacyBarrelCount,
    'proOwnedLegacyBarrelCount': proOwnedLegacyBarrelCount,
    'coreOrSharedLegacyBarrelCount': coreOrSharedLegacyBarrelFiles.length,
    'migratedFilesStillUsingLegacyBarrel': List<String>.from(
      migratedFilesStillUsingLegacyBarrel,
    ),
    'legacyBarrelFiles': [for (final file in legacyBarrelFiles) file.toJson()],
  };
}

/// Scans the Tenun package tests/examples for legacy barrel imports.
TenunLegacyTestImportAudit auditTenunLegacyTestImports({
  required Directory tenunPackageRoot,
  Iterable<String> directories = const ['test', 'examples'],
  Iterable<String> migratedFiles = const [],
  TenunPackageSplitManifest? splitManifest,
}) {
  final proSignals = _commercialProSignals(
    splitManifest ?? tenunPackageSplitManifest,
  );
  final legacyFiles = <TenunLegacyBarrelImportFile>[];
  final migratedSet = migratedFiles.map(_normalizePath).toSet();
  final dirtyMigratedFiles = <String>[];

  for (final file in _dartFilesIn(tenunPackageRoot, directories)) {
    final relativePath = _relativePackagePath(file, tenunPackageRoot);
    final source = file.readAsStringSync();
    final usesLegacyBarrel = _legacyBarrelImportPattern.hasMatch(source);

    if (!usesLegacyBarrel) {
      continue;
    }

    if (migratedSet.contains(_normalizePath(relativePath))) {
      dirtyMigratedFiles.add(relativePath);
    }

    legacyFiles.add(
      TenunLegacyBarrelImportFile(
        relativePath: relativePath,
        matchedProTypeStrings: _matchedProTypes(
          source,
          relativePath,
          proSignals,
        ),
      ),
    );
  }

  legacyFiles.sort((first, second) {
    return first.relativePath.compareTo(second.relativePath);
  });
  dirtyMigratedFiles.sort();

  return TenunLegacyTestImportAudit(
    legacyBarrelFiles: List.unmodifiable(legacyFiles),
    migratedFilesStillUsingLegacyBarrel: List.unmodifiable(dirtyMigratedFiles),
  );
}

final RegExp _legacyBarrelImportPattern = RegExp(
  r'''^\s*import\s+['"]package:tenun/tenun\.dart['"]''',
  multiLine: true,
);

List<File> _dartFilesIn(Directory root, Iterable<String> directories) {
  final files = <File>[];

  for (final directoryName in directories) {
    final directory = Directory('${root.path}/$directoryName');
    if (!directory.existsSync()) {
      continue;
    }

    files.addAll(
      directory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart')),
    );
  }

  files.sort((first, second) => first.path.compareTo(second.path));
  return files;
}

Map<String, String> _commercialProSignals(
  TenunPackageSplitManifest splitManifest,
) {
  return {
    for (final entry in splitManifest.commercialProEntries)
      _normalizeSignal(entry.typeString): entry.typeString,
  }..remove('');
}

List<String> _matchedProTypes(
  String source,
  String relativePath,
  Map<String, String> signals,
) {
  final searchable = _normalizeSignal('$relativePath\n$source');
  final matches = <String>[];

  for (final entry in signals.entries) {
    if (searchable.contains(entry.key)) {
      matches.add(entry.value);
    }
  }

  matches.sort();
  return List.unmodifiable(matches);
}

String _relativePackagePath(File file, Directory packageRoot) {
  final rootPath = _normalizePath(packageRoot.absolute.path);
  final filePath = _normalizePath(file.absolute.path);
  if (!filePath.startsWith('$rootPath/')) {
    return filePath;
  }
  return filePath.substring(rootPath.length + 1);
}

String _normalizePath(String path) {
  return path.replaceAll(r'\', '/');
}

String _normalizeSignal(String value) {
  return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
}
