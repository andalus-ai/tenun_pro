import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import 'tenun_pro_manifest.dart';

/// Describes one public Tenun Pro entrypoint and its commercial entitlement.
class TenunProEntrypointProfile {
  const TenunProEntrypointProfile({required this.section});

  final TenunProManifestSection section;

  String get id => section.id;

  String get label => section.label;

  String get description => section.description;

  TenunProEntitlement get entitlement => section.entitlement;

  Set<TenunProEntitlement> get requiredEntitlements => {entitlement};

  String get publicEntrypoint => section.publicEntrypoint;

  String get publicEntrypointPath => section.publicEntrypointPath;

  String get importStatement => "import '$publicEntrypoint';";

  String get packageName => section.targetPublicApiPackage.packageName;

  TenunProPackageInstallGuide get packageInstall {
    return TenunProPackageInstallGuide(
      packageName: packageName,
      publicEntrypoint: publicEntrypoint,
    );
  }

  RegistrationBundle get bundle => section.bundle;

  String get bundleGetterName => _bundleGetterName(entitlement);

  String get registrationFunctionName => _registrationFunctionName(entitlement);

  TenunProEntrypointQuickStart get quickStart => TenunProEntrypointQuickStart(
    importStatement: importStatement,
    bundleGetterName: bundleGetterName,
    registrationFunctionName: registrationFunctionName,
    entitlementName: entitlement.name,
  );

  TenunProEntrypointOnboardingGuide get onboardingGuide {
    return TenunProEntrypointOnboardingGuide(
      entrypointLabel: label,
      packageInstall: packageInstall,
      quickStart: quickStart,
      chartTypeNames: chartTypeNames,
    );
  }

  Set<ChartType> get chartTypes => section.chartTypes;

  int get chartCount => chartTypes.length;

  bool get requiresCommercialLicense => true;

  bool get usesUmbrellaEntrypoint {
    return section.usesUmbrellaEntrypoint;
  }

  List<String> get chartTypeNames {
    final names = [for (final type in chartTypes) chartTypeToString(type)]
      ..sort();
    return List.unmodifiable(names);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'entitlement': entitlement.name,
    'requiredEntitlements': [
      for (final entitlement in requiredEntitlements) entitlement.name,
    ],
    'publicEntrypoint': publicEntrypoint,
    'publicEntrypointPath': publicEntrypointPath,
    'importStatement': importStatement,
    'packageName': packageName,
    'packageInstall': packageInstall.toJson(),
    'bundleName': bundle.name,
    'bundleGetterName': bundleGetterName,
    'registrationFunctionName': registrationFunctionName,
    'quickStart': quickStart.toJson(),
    'onboardingGuide': onboardingGuide.toJson(),
    'chartCount': chartCount,
    'chartTypes': chartTypeNames,
    'requiresCommercialLicense': requiresCommercialLicense,
    'usesUmbrellaEntrypoint': usesUmbrellaEntrypoint,
  };
}

/// Copy-ready dependency setup options for a commercial Tenun Pro package.
class TenunProPackageInstallGuide {
  const TenunProPackageInstallGuide({
    required this.packageName,
    required this.publicEntrypoint,
  });

  final String packageName;
  final String publicEntrypoint;

  List<TenunProPackageDistributionOption> get distributionOptions {
    return List.unmodifiable([
      TenunProPackageDistributionOption(
        channel: TenunProPackageDistributionChannel.privateHosted,
        packageName: packageName,
        publicEntrypoint: publicEntrypoint,
      ),
      TenunProPackageDistributionOption(
        channel: TenunProPackageDistributionChannel.premiumGit,
        packageName: packageName,
        publicEntrypoint: publicEntrypoint,
      ),
    ]);
  }

  TenunProPackageDistributionOption get recommendedDistribution {
    return distributionOptions.first;
  }

  String get dartPubAddCommand => 'dart pub add $packageName';

  String get flutterPubAddCommand => 'flutter pub add $packageName';

  List<String> get privateHostedPubspecLines {
    return List.unmodifiable(
      _distributionOption(
        TenunProPackageDistributionChannel.privateHosted,
      ).pubspecLines,
    );
  }

  String get privateHostedPubspecSnippet {
    return privateHostedPubspecLines.join('\n');
  }

  List<String> get gitPubspecLines {
    return List.unmodifiable(
      _distributionOption(
        TenunProPackageDistributionChannel.premiumGit,
      ).pubspecLines,
    );
  }

  String get gitPubspecSnippet => gitPubspecLines.join('\n');

  TenunProPackageDistributionOption _distributionOption(
    TenunProPackageDistributionChannel channel,
  ) {
    return distributionOptions.firstWhere(
      (option) => option.channel == channel,
    );
  }

  Map<String, dynamic> toJson() => {
    'packageName': packageName,
    'publicEntrypoint': publicEntrypoint,
    'recommendedDistribution': recommendedDistribution.toJson(),
    'distributionOptions': [
      for (final option in distributionOptions) option.toJson(),
    ],
    'dartPubAddCommand': dartPubAddCommand,
    'flutterPubAddCommand': flutterPubAddCommand,
    'privateHostedPubspecSnippet': privateHostedPubspecSnippet,
    'gitPubspecSnippet': gitPubspecSnippet,
  };
}

/// Supported commercial delivery channels for the Tenun Pro package.
enum TenunProPackageDistributionChannel { privateHosted, premiumGit }

extension TenunProPackageDistributionChannelInfo
    on TenunProPackageDistributionChannel {
  String get id {
    return switch (this) {
      TenunProPackageDistributionChannel.privateHosted => 'private_hosted',
      TenunProPackageDistributionChannel.premiumGit => 'premium_git',
    };
  }

  String get label {
    return switch (this) {
      TenunProPackageDistributionChannel.privateHosted => 'Private hosted pub',
      TenunProPackageDistributionChannel.premiumGit => 'Premium git',
    };
  }

  String get description {
    return switch (this) {
      TenunProPackageDistributionChannel.privateHosted =>
        'Commercial package served from an authenticated private pub host.',
      TenunProPackageDistributionChannel.premiumGit =>
        'Commercial package served from a private git repository.',
    };
  }

  bool get isRecommended {
    return this == TenunProPackageDistributionChannel.privateHosted;
  }

  bool get requiresAuthentication => true;

  String get authenticationHint {
    return switch (this) {
      TenunProPackageDistributionChannel.privateHosted =>
        'Configure pub credentials for the private hosted package endpoint.',
      TenunProPackageDistributionChannel.premiumGit =>
        'Grant repository access with SSH keys or a git access token.',
    };
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'isRecommended': isRecommended,
    'requiresAuthentication': requiresAuthentication,
    'authenticationHint': authenticationHint,
  };
}

/// Copy-ready install option for one Tenun Pro distribution channel.
class TenunProPackageDistributionOption {
  const TenunProPackageDistributionOption({
    required this.channel,
    required this.packageName,
    required this.publicEntrypoint,
  });

  final TenunProPackageDistributionChannel channel;
  final String packageName;
  final String publicEntrypoint;

  String get id => channel.id;

  String get label => channel.label;

  String get description => channel.description;

  bool get isRecommended => channel.isRecommended;

  bool get requiresAuthentication => channel.requiresAuthentication;

  String get authenticationHint => channel.authenticationHint;

  List<String> get pubspecLines {
    return switch (channel) {
      TenunProPackageDistributionChannel.privateHosted => [
        'dependencies:',
        '  $packageName:',
        '    hosted: https://pub.your-company.example',
        '    version: ^1.0.0',
      ],
      TenunProPackageDistributionChannel.premiumGit => [
        'dependencies:',
        '  $packageName:',
        '    git:',
        '      url: git@github.com:your-org/$packageName.git',
        '      ref: main',
      ],
    };
  }

  String get pubspecSnippet => pubspecLines.join('\n');

  Map<String, dynamic> toJson() => {
    ...channel.toJson(),
    'packageName': packageName,
    'publicEntrypoint': publicEntrypoint,
    'pubspecSnippet': pubspecSnippet,
  };
}

/// Ordered customer onboarding guide for one Tenun Pro entrypoint.
class TenunProEntrypointOnboardingGuide {
  const TenunProEntrypointOnboardingGuide({
    required this.entrypointLabel,
    required this.packageInstall,
    required this.quickStart,
    required this.chartTypeNames,
  });

  final String entrypointLabel;
  final TenunProPackageInstallGuide packageInstall;
  final TenunProEntrypointQuickStart quickStart;
  final List<String> chartTypeNames;

  TenunProPackageDistributionOption get recommendedDistribution {
    return packageInstall.recommendedDistribution;
  }

  List<TenunProEntrypointOnboardingStep> get steps {
    return List.unmodifiable([
      TenunProEntrypointOnboardingStep(
        id: 'install_package',
        label: 'Install package',
        description:
            'Add the commercial package through the recommended private distribution channel.',
        command: packageInstall.flutterPubAddCommand,
        snippet: recommendedDistribution.pubspecSnippet,
      ),
      TenunProEntrypointOnboardingStep(
        id: 'configure_license',
        label: 'Configure license',
        description:
            'Configure a Tenun Pro license before registering commercial charts.',
        snippet: quickStart.licenseSetupSnippet,
      ),
      TenunProEntrypointOnboardingStep(
        id: 'import_entrypoint',
        label: 'Import entrypoint',
        description:
            'Import the focused Pro entrypoint instead of the umbrella package.',
        snippet: quickStart.importStatement,
      ),
      TenunProEntrypointOnboardingStep(
        id: 'register_charts',
        label: 'Register charts',
        description:
            'Register this commercial chart family with strict license enforcement.',
        snippet: quickStart.strictRegistrationCall,
      ),
      TenunProEntrypointOnboardingStep(
        id: 'verify_scope',
        label: 'Verify scope',
        description:
            'Confirm the entrypoint exposes the expected commercial chart types.',
        snippet: chartTypeNames.join(', '),
      ),
    ]);
  }

  List<String> get stepIds {
    return List.unmodifiable([for (final step in steps) step.id]);
  }

  List<String> get stepLabels {
    return List.unmodifiable([for (final step in steps) step.label]);
  }

  String get summary {
    return '$entrypointLabel onboarding uses '
        '${recommendedDistribution.label} and ${steps.length} setup steps.';
  }

  Map<String, dynamic> toJson() => {
    'entrypointLabel': entrypointLabel,
    'summary': summary,
    'recommendedDistribution': recommendedDistribution.toJson(),
    'stepCount': steps.length,
    'stepIds': stepIds,
    'stepLabels': stepLabels,
    'steps': [for (final step in steps) step.toJson()],
  };
}

/// Copy-ready customer setup step for a Tenun Pro entrypoint.
class TenunProEntrypointOnboardingStep {
  const TenunProEntrypointOnboardingStep({
    required this.id,
    required this.label,
    required this.description,
    this.command,
    this.snippet,
    this.isRequired = true,
  });

  final String id;
  final String label;
  final String description;
  final String? command;
  final String? snippet;
  final bool isRequired;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'isRequired': isRequired,
    if (command != null) 'command': command,
    if (snippet != null) 'snippet': snippet,
  };
}

/// Copy-ready setup snippets for one Tenun Pro public entrypoint.
class TenunProEntrypointQuickStart {
  const TenunProEntrypointQuickStart({
    required this.importStatement,
    required this.bundleGetterName,
    required this.registrationFunctionName,
    required this.entitlementName,
  });

  final String importStatement;
  final String bundleGetterName;
  final String registrationFunctionName;
  final String entitlementName;

  String get licenseStoreName => 'TenunProLicenseStore';

  String get licensePolicyName => 'TenunProLicensePolicy.requireConfigured';

  String get licenseKeyPlaceholder => 'your-license-key';

  String get requiredEntitlementReference {
    return 'TenunProEntitlement.$entitlementName';
  }

  String get permissiveRegistrationCall => '$registrationFunctionName();';

  String get strictRegistrationCall {
    return '$registrationFunctionName(\n'
        '  licensePolicy: $licensePolicyName,\n'
        ');';
  }

  String get bundleReference => bundleGetterName;

  List<String> get licenseSetupLines {
    return List.unmodifiable([
      '$licenseStoreName.configure(',
      '  const TenunProLicense(',
      "    key: '$licenseKeyPlaceholder',",
      '    entitlements: {$requiredEntitlementReference},',
      '  ),',
      ');',
    ]);
  }

  String get licenseSetupSnippet => licenseSetupLines.join('\n');

  List<String> get permissiveSetupLines {
    return List.unmodifiable([
      importStatement,
      '',
      'void main() {',
      '  $permissiveRegistrationCall',
      '}',
    ]);
  }

  String get permissiveSetupSnippet => permissiveSetupLines.join('\n');

  List<String> get strictSetupLines {
    return List.unmodifiable([
      importStatement,
      '',
      'void main() {',
      for (final line in licenseSetupLines) '  $line',
      '  $registrationFunctionName(',
      '    licensePolicy: $licensePolicyName,',
      '  );',
      '}',
    ]);
  }

  String get strictSetupSnippet => strictSetupLines.join('\n');

  Map<String, dynamic> toJson() => {
    'importStatement': importStatement,
    'bundleGetterName': bundleGetterName,
    'bundleReference': bundleReference,
    'registrationFunctionName': registrationFunctionName,
    'entitlementName': entitlementName,
    'licenseStoreName': licenseStoreName,
    'licensePolicyName': licensePolicyName,
    'licenseKeyPlaceholder': licenseKeyPlaceholder,
    'requiredEntitlementReference': requiredEntitlementReference,
    'permissiveRegistrationCall': permissiveRegistrationCall,
    'strictRegistrationCall': strictRegistrationCall,
    'licenseSetupSnippet': licenseSetupSnippet,
    'permissiveSetupSnippet': permissiveSetupSnippet,
    'strictSetupSnippet': strictSetupSnippet,
  };
}

String _bundleGetterName(TenunProEntitlement entitlement) {
  return switch (entitlement) {
    TenunProEntitlement.advancedCartesian =>
      'tenunProAdvancedCartesianChartsBundle',
    TenunProEntitlement.advancedPieRadial =>
      'tenunProAdvancedPieRadialChartsBundle',
    TenunProEntitlement.financial => 'tenunProFinancialChartsBundle',
    TenunProEntitlement.enterpriseAnalytics =>
      'tenunProEnterpriseAnalyticsChartsBundle',
    TenunProEntitlement.hierarchyFlowGraph =>
      'tenunProHierarchyFlowGraphChartsBundle',
    TenunProEntitlement.businessAiMl => 'tenunProBusinessAiMlChartsBundle',
  };
}

String _registrationFunctionName(TenunProEntitlement entitlement) {
  return switch (entitlement) {
    TenunProEntitlement.advancedCartesian =>
      'registerTenunProAdvancedCartesianCharts',
    TenunProEntitlement.advancedPieRadial =>
      'registerTenunProAdvancedPieRadialCharts',
    TenunProEntitlement.financial => 'registerTenunProFinancialCharts',
    TenunProEntitlement.enterpriseAnalytics =>
      'registerTenunProEnterpriseAnalyticsCharts',
    TenunProEntitlement.hierarchyFlowGraph =>
      'registerTenunProHierarchyFlowGraphCharts',
    TenunProEntitlement.businessAiMl => 'registerTenunProBusinessAiMlCharts',
  };
}

List<TenunProEntrypointProfile> get tenunProEntrypointProfiles {
  return List.unmodifiable([
    for (final section in tenunProPackageManifest.sections)
      TenunProEntrypointProfile(section: section),
  ]);
}

TenunProEntrypointProfile tenunProEntrypointProfileForEntitlement(
  TenunProEntitlement entitlement,
) {
  return TenunProEntrypointProfile(
    section: tenunProPackageManifest.sectionForEntitlement(entitlement),
  );
}

TenunProEntrypointProfile? tenunProEntrypointProfileForType(ChartType type) {
  final section = tenunProPackageManifest.sectionForType(type);
  if (section == null) {
    return null;
  }

  return TenunProEntrypointProfile(section: section);
}

TenunProEntrypointProfile? tenunProEntrypointProfileForUri(String uri) {
  final normalizedUri = uri.trim();
  for (final profile in tenunProEntrypointProfiles) {
    if (profile.publicEntrypoint == normalizedUri) {
      return profile;
    }
  }

  return null;
}

TenunProEntrypointProfile get tenunProAdvancedCartesianEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(
    TenunProEntitlement.advancedCartesian,
  );
}

TenunProEntrypointProfile get tenunProAdvancedPieRadialEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(
    TenunProEntitlement.advancedPieRadial,
  );
}

TenunProEntrypointProfile get tenunProFinancialEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(TenunProEntitlement.financial);
}

TenunProEntrypointProfile get tenunProEnterpriseAnalyticsEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(
    TenunProEntitlement.enterpriseAnalytics,
  );
}

TenunProEntrypointProfile get tenunProHierarchyFlowGraphEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(
    TenunProEntitlement.hierarchyFlowGraph,
  );
}

TenunProEntrypointProfile get tenunProBusinessAiMlEntrypointProfile {
  return tenunProEntrypointProfileForEntitlement(
    TenunProEntitlement.businessAiMl,
  );
}
