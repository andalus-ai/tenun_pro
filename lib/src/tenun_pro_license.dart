import 'tenun_pro_entitlement.dart';

/// Controls how Tenun Pro APIs enforce license configuration.
enum TenunProLicensePolicy {
  /// Allows Pro APIs to register without a configured license.
  ///
  /// Useful for local development, examples, CI, and internal package tests.
  permissive,

  /// Requires [TenunProLicenseStore.configure] to be called with a valid,
  /// non-expired license before Pro APIs can be registered.
  requireConfigured,
}

extension TenunProLicensePolicyInfo on TenunProLicensePolicy {
  bool get requiresConfigured =>
      this == TenunProLicensePolicy.requireConfigured;
}

/// Describes one configured commercial Tenun Pro license.
class TenunProLicense {
  const TenunProLicense({
    required this.key,
    this.customerId,
    this.plan,
    this.expiresAt,
    this.entitlements = const <TenunProEntitlement>{},
  });

  final String key;
  final String? customerId;
  final String? plan;
  final DateTime? expiresAt;
  final Set<TenunProEntitlement> entitlements;

  bool get isConfigured => key.trim().isNotEmpty;

  bool get grantsAllEntitlements => entitlements.isEmpty;

  bool allowsEntitlement(TenunProEntitlement entitlement) {
    return grantsAllEntitlements || entitlements.contains(entitlement);
  }

  bool allowsEntitlements(Iterable<TenunProEntitlement> entitlements) {
    return entitlements.every(allowsEntitlement);
  }

  bool get isExpired {
    final expiry = expiresAt;
    if (expiry == null) {
      return false;
    }

    return DateTime.now().isAfter(expiry);
  }
}

/// Holds the active Tenun Pro license for registration-time validation.
class TenunProLicenseStore {
  TenunProLicenseStore._();

  static TenunProLicense? _current;

  static TenunProLicense? get current => _current;

  static bool get isConfigured => _current?.isConfigured ?? false;

  static void configure(TenunProLicense license) {
    if (!license.isConfigured) {
      throw const TenunProLicenseException('License key must not be empty.');
    }

    _current = license;
  }

  static void clear() {
    _current = null;
  }

  static TenunProLicense requireConfigured() {
    final license = _current;
    if (license == null || !license.isConfigured) {
      throw const TenunProLicenseException(
        'Tenun Pro is not licensed. Call TenunProLicenseStore.configure() '
        'during app startup.',
      );
    }

    if (license.isExpired) {
      throw const TenunProLicenseException('Tenun Pro license is expired.');
    }

    return license;
  }

  static TenunProLicense? validatePolicy(
    TenunProLicensePolicy policy, {
    Iterable<TenunProEntitlement> requiredEntitlements =
        const <TenunProEntitlement>[],
  }) {
    if (!policy.requiresConfigured) {
      return _current;
    }

    final license = requireConfigured();
    final missingEntitlements = [
      for (final entitlement in requiredEntitlements)
        if (!license.allowsEntitlement(entitlement)) entitlement,
    ];

    if (missingEntitlements.isNotEmpty) {
      throw TenunProLicenseException(
        'Tenun Pro license does not include entitlement(s): '
        '${missingEntitlements.map((entitlement) => entitlement.name).join(', ')}.',
      );
    }

    return license;
  }
}

/// Exception thrown when Tenun Pro license validation fails.
class TenunProLicenseException implements Exception {
  const TenunProLicenseException(this.message);

  final String message;

  @override
  String toString() => 'TenunProLicenseException: $message';
}
