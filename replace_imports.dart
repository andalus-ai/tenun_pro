import 'dart:io';

void main() {
  final dir = Directory('.');
  final files = dir.listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.contains('.dart_tool'));

  for (final file in files) {
    String content = file.readAsStringSync();
    bool changed = false;

    // Replace package:tenun_core/core/ -> package:tenun_core/core/
    if (content.contains('package:tenun_core/core/')) {
      content = content.replaceAll('package:tenun_core/core/', 'package:tenun_core/core/');
      changed = true;
    }
    
    // Replace package:tenun_core/registry/ -> package:tenun_core/registry/
    if (content.contains('package:tenun_core/registry/')) {
      content = content.replaceAll('package:tenun_core/registry/', 'package:tenun_core/registry/');
      changed = true;
    }

    // Replace package:tenun_core/tenun_core.dart -> package:tenun_core/tenun_core.dart
    // (Only in specific files or if they actually use core types, but let's do a smart replace where it matters)
    if (content.contains('package:tenun_core/tenun_core.dart')) {
      // In tenun_pro_tier.dart and test files, if ChartType/ChartRegistry is used, we need tenun_core.dart
      content = content.replaceAll('package:tenun_core/tenun_core.dart', 'package:tenun_core/tenun_core.dart');
      changed = true;
    }

    if (changed) {
      file.writeAsStringSync(content);
      print('Updated ${file.path}');
    }
  }
}
