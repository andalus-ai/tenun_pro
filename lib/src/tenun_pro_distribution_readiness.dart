import 'tenun_pro_entrypoint_profile.dart';

/// Reports a commercial distribution issue for a Tenun Pro entrypoint.
class TenunProDistributionReadinessIssue {
  const TenunProDistributionReadinessIssue({
    required this.code,
    required this.message,
    this.profileId,
    this.channelId,
  });

  final String code;
  final String message;
  final String? profileId;
  final String? channelId;

  Map<String, dynamic> toJson() => {
    'code': code,
    'message': message,
    if (profileId != null) 'profileId': profileId,
    if (channelId != null) 'channelId': channelId,
  };
}

/// Summarizes which focused Pro entrypoints expose one distribution channel.
class TenunProDistributionChannelCoverage {
  const TenunProDistributionChannelCoverage({
    required this.id,
    required this.label,
    required this.description,
    required this.profileIds,
    required this.isRecommended,
    required this.requiresAuthentication,
    required this.authenticationHint,
  });

  final String id;
  final String label;
  final String description;
  final List<String> profileIds;
  final bool isRecommended;
  final bool requiresAuthentication;
  final String authenticationHint;

  int get profileCount => profileIds.length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'description': description,
    'profileCount': profileCount,
    'profileIds': List<String>.from(profileIds),
    'isRecommended': isRecommended,
    'requiresAuthentication': requiresAuthentication,
    'authenticationHint': authenticationHint,
  };
}

/// Audits whether Tenun Pro entrypoints are ready for commercial distribution.
class TenunProDistributionReadinessReport {
  const TenunProDistributionReadinessReport({required this.profiles});

  final List<TenunProEntrypointProfile> profiles;

  int get entrypointCount => profiles.length;

  List<TenunProDistributionReadinessIssue> get issues {
    final out = <TenunProDistributionReadinessIssue>[];

    if (profiles.isEmpty) {
      out.add(
        const TenunProDistributionReadinessIssue(
          code: 'missing_entrypoint_profiles',
          message:
              'Commercial distribution readiness requires at least one Pro entrypoint profile.',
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

  List<TenunProDistributionChannelCoverage> get channelCoverage {
    final byId = <String, _DistributionChannelCoverageBuilder>{};

    for (final profile in profiles) {
      for (final option in profile.packageInstall.distributionOptions) {
        byId
            .putIfAbsent(
              option.id,
              () => _DistributionChannelCoverageBuilder(option),
            )
            .addProfile(profile.id);
      }
    }

    return List.unmodifiable([
      for (final builder in byId.values) builder.build(),
    ]);
  }

  List<String> get channelIds {
    return List.unmodifiable([
      for (final channel in channelCoverage) channel.id,
    ]);
  }

  bool get hasPrivateHostedDistribution {
    return channelIds.contains(
      TenunProPackageDistributionChannel.privateHosted.id,
    );
  }

  bool get hasPremiumGitDistribution {
    return channelIds.contains(
      TenunProPackageDistributionChannel.premiumGit.id,
    );
  }

  bool get hasRecommendedPrivateHostedDistribution {
    if (profiles.isEmpty) {
      return false;
    }

    return profiles.every((profile) {
      return profile.packageInstall.recommendedDistribution.id ==
          TenunProPackageDistributionChannel.privateHosted.id;
    });
  }

  String get summary {
    final entrypointLabel = entrypointCount == 1 ? 'entrypoint' : 'entrypoints';
    final channelLabel = channelCoverage.length == 1 ? 'channel' : 'channels';

    if (isReady) {
      return '$entrypointCount commercial $entrypointLabel expose '
          '${channelCoverage.length} distribution $channelLabel.';
    }

    return '${issues.length} commercial distribution '
        '${issues.length == 1 ? 'issue' : 'issues'} need review.';
  }

  Map<String, dynamic> toJson() => {
    'isReady': isReady,
    'summary': summary,
    'entrypointCount': entrypointCount,
    'channelCount': channelCoverage.length,
    'channelIds': channelIds,
    'hasPrivateHostedDistribution': hasPrivateHostedDistribution,
    'hasPremiumGitDistribution': hasPremiumGitDistribution,
    'hasRecommendedPrivateHostedDistribution':
        hasRecommendedPrivateHostedDistribution,
    'issueCount': issues.length,
    'issues': [for (final issue in issues) issue.toJson()],
    'channelCoverage': [
      for (final coverage in channelCoverage) coverage.toJson(),
    ],
  };
}

/// Audits the focused Tenun Pro entrypoints used for commercial distribution.
TenunProDistributionReadinessReport auditTenunProDistributionReadiness({
  Iterable<TenunProEntrypointProfile>? profiles,
}) {
  return TenunProDistributionReadinessReport(
    profiles: List.unmodifiable(profiles ?? tenunProEntrypointProfiles),
  );
}

List<TenunProDistributionReadinessIssue> _profileIssues(
  TenunProEntrypointProfile profile,
) {
  final issues = <TenunProDistributionReadinessIssue>[];
  final install = profile.packageInstall;
  final options = install.distributionOptions;

  if (options.isEmpty) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'missing_distribution_options',
        message:
            'Entrypoint "${profile.label}" must expose commercial distribution options.',
        profileId: profile.id,
      ),
    );
    return issues;
  }

  final ids = <String>{};
  final recommended = <TenunProPackageDistributionOption>[];

  for (final option in options) {
    if (!ids.add(option.id)) {
      issues.add(
        TenunProDistributionReadinessIssue(
          code: 'duplicate_distribution_channel',
          message:
              'Entrypoint "${profile.label}" declares duplicate distribution channel "${option.id}".',
          profileId: profile.id,
          channelId: option.id,
        ),
      );
    }

    if (option.isRecommended) {
      recommended.add(option);
    }

    if (!option.requiresAuthentication) {
      issues.add(
        TenunProDistributionReadinessIssue(
          code: 'distribution_channel_without_authentication',
          message:
              'Commercial distribution channel "${option.label}" must require authentication.',
          profileId: profile.id,
          channelId: option.id,
        ),
      );
    }

    if (option.authenticationHint.trim().isEmpty) {
      issues.add(
        TenunProDistributionReadinessIssue(
          code: 'missing_distribution_authentication_hint',
          message:
              'Distribution channel "${option.label}" must explain how customers authenticate.',
          profileId: profile.id,
          channelId: option.id,
        ),
      );
    }

    if (!option.pubspecSnippet.contains(install.packageName)) {
      issues.add(
        TenunProDistributionReadinessIssue(
          code: 'distribution_snippet_missing_package',
          message:
              'Distribution channel "${option.label}" pubspec snippet must include package "${install.packageName}".',
          profileId: profile.id,
          channelId: option.id,
        ),
      );
    }
  }

  if (recommended.isEmpty) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'missing_recommended_distribution',
        message:
            'Entrypoint "${profile.label}" must mark one commercial distribution channel as recommended.',
        profileId: profile.id,
      ),
    );
  } else if (recommended.length > 1) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'multiple_recommended_distributions',
        message:
            'Entrypoint "${profile.label}" should mark only one commercial distribution channel as recommended.',
        profileId: profile.id,
      ),
    );
  } else if (recommended.single.id !=
      TenunProPackageDistributionChannel.privateHosted.id) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'recommended_distribution_not_private_hosted',
        message:
            'Entrypoint "${profile.label}" should recommend the private hosted pub channel.',
        profileId: profile.id,
        channelId: recommended.single.id,
      ),
    );
  }

  if (!ids.contains(TenunProPackageDistributionChannel.privateHosted.id)) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'missing_private_hosted_distribution',
        message:
            'Entrypoint "${profile.label}" must expose a private hosted pub distribution channel.',
        profileId: profile.id,
      ),
    );
  }

  if (!ids.contains(TenunProPackageDistributionChannel.premiumGit.id)) {
    issues.add(
      TenunProDistributionReadinessIssue(
        code: 'missing_premium_git_distribution',
        message:
            'Entrypoint "${profile.label}" must expose a premium git fallback distribution channel.',
        profileId: profile.id,
      ),
    );
  }

  return issues;
}

class _DistributionChannelCoverageBuilder {
  _DistributionChannelCoverageBuilder(this.option);

  final TenunProPackageDistributionOption option;
  final List<String> profileIds = [];

  void addProfile(String profileId) {
    if (!profileIds.contains(profileId)) {
      profileIds.add(profileId);
    }
  }

  TenunProDistributionChannelCoverage build() {
    return TenunProDistributionChannelCoverage(
      id: option.id,
      label: option.label,
      description: option.description,
      profileIds: List.unmodifiable(profileIds),
      isRecommended: option.isRecommended,
      requiresAuthentication: option.requiresAuthentication,
      authenticationHint: option.authenticationHint,
    );
  }
}
