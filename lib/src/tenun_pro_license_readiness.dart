import 'tenun_pro_entrypoint_profile.dart';

const _strictLicensePolicyName = 'TenunProLicensePolicy.requireConfigured';

/// Reports a commercial license setup issue for a Tenun Pro entrypoint.
class TenunProLicenseReadinessIssue {
  const TenunProLicenseReadinessIssue({
    required this.code,
    required this.message,
    this.profileId,
    this.entitlement,
  });

  final String code;
  final String message;
  final String? profileId;
  final String? entitlement;

  Map<String, dynamic> toJson() => {
    'code': code,
    'message': message,
    if (profileId != null) 'profileId': profileId,
    if (entitlement != null) 'entitlement': entitlement,
  };
}

/// Summarizes license coverage for one focused Tenun Pro entrypoint.
class TenunProLicenseEntrypointCoverage {
  const TenunProLicenseEntrypointCoverage({
    required this.profileId,
    required this.label,
    required this.entitlements,
    required this.licensePolicyName,
    required this.requiresCommercialLicense,
    required this.hasLicenseSetupStep,
    required this.hasStrictRegistration,
  });

  final String profileId;
  final String label;
  final List<String> entitlements;
  final String licensePolicyName;
  final bool requiresCommercialLicense;
  final bool hasLicenseSetupStep;
  final bool hasStrictRegistration;

  Map<String, dynamic> toJson() => {
    'profileId': profileId,
    'label': label,
    'entitlements': List<String>.from(entitlements),
    'licensePolicyName': licensePolicyName,
    'requiresCommercialLicense': requiresCommercialLicense,
    'hasLicenseSetupStep': hasLicenseSetupStep,
    'hasStrictRegistration': hasStrictRegistration,
  };
}

/// Audits whether Tenun Pro entrypoints are ready for strict license use.
class TenunProLicenseReadinessReport {
  const TenunProLicenseReadinessReport({required this.profiles});

  final List<TenunProEntrypointProfile> profiles;

  int get entrypointCount => profiles.length;

  List<TenunProLicenseReadinessIssue> get issues {
    final out = <TenunProLicenseReadinessIssue>[];

    if (profiles.isEmpty) {
      out.add(
        const TenunProLicenseReadinessIssue(
          code: 'missing_entrypoint_profiles',
          message:
              'Commercial license readiness requires at least one Pro entrypoint profile.',
        ),
      );
    }

    for (final profile in profiles) {
      out.addAll(_profileIssues(profile));
    }

    return List.unmodifiable(out);
  }

  bool get isReady => issues.isEmpty;

  List<String> get issueMessages {
    return List.unmodifiable([for (final issue in issues) issue.message]);
  }

  List<String> get entitlementNames {
    final seen = <String>{};
    final out = <String>[];

    for (final profile in profiles) {
      for (final entitlement in profile.requiredEntitlements) {
        if (seen.add(entitlement.name)) {
          out.add(entitlement.name);
        }
      }
    }

    return List.unmodifiable(out);
  }

  List<TenunProLicenseEntrypointCoverage> get coverage {
    return List.unmodifiable([
      for (final profile in profiles) _coverageForProfile(profile),
    ]);
  }

  bool get usesStrictPolicy {
    if (profiles.isEmpty) {
      return false;
    }

    return profiles.every(
      (profile) =>
          profile.quickStart.licensePolicyName == _strictLicensePolicyName,
    );
  }

  bool get coversAllEntitlements {
    return entitlementNames.length == profiles.length;
  }

  String get summary {
    final entrypointLabel = entrypointCount == 1 ? 'entrypoint' : 'entrypoints';
    final entitlementLabel = entitlementNames.length == 1
        ? 'entitlement'
        : 'entitlements';

    if (isReady) {
      return '$entrypointCount commercial $entrypointLabel cover '
          '${entitlementNames.length} licensed $entitlementLabel.';
    }

    return '${issues.length} commercial license '
        '${issues.length == 1 ? 'issue' : 'issues'} need review.';
  }

  Map<String, dynamic> toJson() => {
    'isReady': isReady,
    'summary': summary,
    'entrypointCount': entrypointCount,
    'entitlementCount': entitlementNames.length,
    'entitlements': entitlementNames,
    'strictPolicyName': _strictLicensePolicyName,
    'usesStrictPolicy': usesStrictPolicy,
    'coversAllEntitlements': coversAllEntitlements,
    'issueCount': issues.length,
    'issues': [for (final issue in issues) issue.toJson()],
    'coverage': [for (final entry in coverage) entry.toJson()],
  };
}

/// Audits the focused Tenun Pro entrypoints used for licensed registration.
TenunProLicenseReadinessReport auditTenunProLicenseReadiness({
  Iterable<TenunProEntrypointProfile>? profiles,
}) {
  return TenunProLicenseReadinessReport(
    profiles: List.unmodifiable(profiles ?? tenunProEntrypointProfiles),
  );
}

TenunProLicenseEntrypointCoverage _coverageForProfile(
  TenunProEntrypointProfile profile,
) {
  return TenunProLicenseEntrypointCoverage(
    profileId: profile.id,
    label: profile.label,
    entitlements: [
      for (final entitlement in profile.requiredEntitlements) entitlement.name,
    ],
    licensePolicyName: profile.quickStart.licensePolicyName,
    requiresCommercialLicense: profile.requiresCommercialLicense,
    hasLicenseSetupStep: profile.onboardingGuide.stepIds.contains(
      'configure_license',
    ),
    hasStrictRegistration: profile.quickStart.strictRegistrationCall.contains(
      profile.quickStart.licensePolicyName,
    ),
  );
}

List<TenunProLicenseReadinessIssue> _profileIssues(
  TenunProEntrypointProfile profile,
) {
  final issues = <TenunProLicenseReadinessIssue>[];
  final quickStart = profile.quickStart;

  if (!profile.requiresCommercialLicense) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'entrypoint_without_commercial_license',
        message:
            'Entrypoint "${profile.label}" must require a commercial license.',
        profileId: profile.id,
      ),
    );
  }

  if (profile.requiredEntitlements.isEmpty) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'missing_required_entitlement',
        message:
            'Entrypoint "${profile.label}" must declare at least one required entitlement.',
        profileId: profile.id,
      ),
    );
  }

  if (quickStart.licensePolicyName != _strictLicensePolicyName) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'non_strict_license_policy',
        message:
            'Entrypoint "${profile.label}" must use $_strictLicensePolicyName.',
        profileId: profile.id,
      ),
    );
  }

  if (!quickStart.strictRegistrationCall.contains(_strictLicensePolicyName)) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'strict_registration_missing_policy',
        message:
            'Entrypoint "${profile.label}" strict registration snippet must include $_strictLicensePolicyName.',
        profileId: profile.id,
      ),
    );
  }

  if (!quickStart.licenseSetupSnippet.contains(
    'TenunProLicenseStore.configure',
  )) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'missing_license_store_configuration',
        message:
            'Entrypoint "${profile.label}" must show TenunProLicenseStore.configure().',
        profileId: profile.id,
      ),
    );
  }

  for (final entitlement in profile.requiredEntitlements) {
    final reference = 'TenunProEntitlement.${entitlement.name}';
    if (!quickStart.licenseSetupSnippet.contains(reference)) {
      issues.add(
        TenunProLicenseReadinessIssue(
          code: 'missing_license_entitlement_reference',
          message:
              'Entrypoint "${profile.label}" license setup must include $reference.',
          profileId: profile.id,
          entitlement: entitlement.name,
        ),
      );
    }
  }

  if (!profile.onboardingGuide.stepIds.contains('configure_license')) {
    issues.add(
      TenunProLicenseReadinessIssue(
        code: 'onboarding_missing_license_step',
        message:
            'Entrypoint "${profile.label}" onboarding guide must include a license setup step.',
        profileId: profile.id,
      ),
    );
  }

  return issues;
}
