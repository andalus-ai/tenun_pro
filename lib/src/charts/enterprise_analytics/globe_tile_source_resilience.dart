import 'dart:typed_data';

import 'globe_tiles.dart';

/// Structured provider failure that preserves retry and server timing hints.
///
/// Source adapters should translate provider-specific responses into this
/// neutral error instead of leaking HTTP client types into Tenun.
class GlobeTileSourceException implements Exception {
  const GlobeTileSourceException(
    this.message, {
    this.retryable = false,
    this.retryAfter,
    this.statusCode,
    this.cause,
  });

  final String message;
  final bool retryable;
  final Duration? retryAfter;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => 'GlobeTileSourceException: $message';
}

/// Raised when a source circuit is open and requests are temporarily blocked.
class GlobeTileSourceCircuitOpenException implements Exception {
  const GlobeTileSourceCircuitOpenException({
    required this.sourceId,
    required this.retryAt,
  });

  final String sourceId;
  final DateTime retryAt;

  Duration get retryAfter {
    final remaining = retryAt.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  String toString() =>
      'Tile source "$sourceId" circuit is open until $retryAt.';
}

typedef GlobeTileSourceFailureClassifier = bool Function(Object error);
typedef GlobeTileSourceClock = DateTime Function();

/// Circuit-breaker states exposed for diagnostics and UI.
enum GlobeTileSourceCircuitState { closed, open, halfOpen }

/// A request permit issued by [GlobeTileSourceCircuitBreaker].
///
/// Permits prevent late completions from requests made before an opened
/// circuit from accidentally closing a newer circuit generation.
class GlobeTileSourceCircuitPermit {
  const GlobeTileSourceCircuitPermit._(this._generation, this._isProbe);

  final int _generation;
  final bool _isProbe;
}

/// A small circuit breaker for one source.
///
/// After [failureThreshold] retryable failures, requests are rejected for
/// [openDuration]. Once that interval expires, exactly one probe is admitted.
/// A successful probe closes the circuit; a failed probe opens it again.
class GlobeTileSourceCircuitBreaker {
  GlobeTileSourceCircuitBreaker({
    this.failureThreshold = 5,
    this.openDuration = const Duration(seconds: 30),
    GlobeTileSourceClock? clock,
  }) : _clock = clock ?? DateTime.now {
    if (failureThreshold <= 0 || openDuration <= Duration.zero) {
      throw ArgumentError('Circuit-breaker limits must be positive.');
    }
  }

  final int failureThreshold;
  final Duration openDuration;
  final GlobeTileSourceClock _clock;

  int _consecutiveFailures = 0;
  DateTime? _openedAt;
  bool _probeInFlight = false;
  int _generation = 0;

  GlobeTileSourceCircuitState get state {
    final openedAt = _openedAt;
    if (openedAt == null) return GlobeTileSourceCircuitState.closed;
    if (_clock().isBefore(openedAt.add(openDuration))) {
      return GlobeTileSourceCircuitState.open;
    }
    return GlobeTileSourceCircuitState.halfOpen;
  }

  int get consecutiveFailures => _consecutiveFailures;
  DateTime? get retryAt => _openedAt?.add(openDuration);

  /// Admits a request or throws while the circuit is open.
  ///
  /// Exactly one permit is issued while half-open; concurrent callers are
  /// rejected until that probe completes.
  GlobeTileSourceCircuitPermit beforeRequest(String sourceId) {
    final current = state;
    if (current == GlobeTileSourceCircuitState.open) {
      throw GlobeTileSourceCircuitOpenException(
        sourceId: sourceId,
        retryAt: retryAt!,
      );
    }
    if (current == GlobeTileSourceCircuitState.halfOpen) {
      if (_probeInFlight) {
        throw GlobeTileSourceCircuitOpenException(
          sourceId: sourceId,
          retryAt: _clock().add(const Duration(milliseconds: 250)),
        );
      }
      _probeInFlight = true;
      return GlobeTileSourceCircuitPermit._(_generation, true);
    }
    return GlobeTileSourceCircuitPermit._(_generation, false);
  }

  void recordSuccess(GlobeTileSourceCircuitPermit permit) {
    if (permit._generation != _generation) return;
    if (_openedAt != null && !permit._isProbe) return;
    _consecutiveFailures = 0;
    _openedAt = null;
    _probeInFlight = false;
    if (permit._isProbe) _generation++;
  }

  void recordRetryableFailure(GlobeTileSourceCircuitPermit permit) {
    if (permit._generation != _generation) return;
    _probeInFlight = false;
    _consecutiveFailures++;
    if (_consecutiveFailures >= failureThreshold) {
      _openedAt = _clock();
      _generation++;
    }
  }

  /// Releases a half-open probe without counting a non-retryable error.
  ///
  /// The circuit remains open for another interval if the probe failed.
  void recordNonRetryableFailure(GlobeTileSourceCircuitPermit permit) {
    if (permit._generation != _generation) return;
    if (permit._isProbe) {
      _openedAt = _clock();
      _generation++;
    }
    _probeInFlight = false;
  }

  /// Clears breaker history, for explicit operator recovery.
  void reset() {
    _consecutiveFailures = 0;
    _openedAt = null;
    _probeInFlight = false;
    _generation++;
  }
}

/// Retry policy for a source adapter, including provider Retry-After hints.
///
/// The provider hint is treated as a minimum delay; a longer local backoff
/// wins. Attempts include the initial request (so maxAttempts must be >= 1).
class GlobeTileSourceRetryPolicy {
  const GlobeTileSourceRetryPolicy({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 200),
    this.multiplier = 2,
    this.maximumDelay = const Duration(seconds: 10),
  });

  final int maxAttempts;
  final Duration initialDelay;
  final double multiplier;
  final Duration maximumDelay;

  void validate() {
    if (maxAttempts < 1 ||
        initialDelay.isNegative ||
        maximumDelay.isNegative ||
        maximumDelay < initialDelay ||
        !multiplier.isFinite ||
        multiplier < 1) {
      throw ArgumentError('Invalid tile-source retry policy.');
    }
  }

  Duration delayBeforeRetry(int failedAttempt, {Duration? retryAfter}) {
    validate();
    if (failedAttempt <= 0) {
      throw ArgumentError.value(failedAttempt, 'failedAttempt');
    }
    var micros = initialDelay.inMicroseconds.toDouble();
    for (var i = 1;
        i < failedAttempt && micros < maximumDelay.inMicroseconds;
        i++) {
      micros = (micros * multiplier)
          .clamp(0, maximumDelay.inMicroseconds.toDouble())
          .toDouble();
    }
    final localDelay = Duration(microseconds: micros.floor());
    if (retryAfter == null || retryAfter.isNegative) return localDelay;
    return retryAfter > localDelay ? retryAfter : localDelay;
  }
}

/// Decorates a raster source with classified retries and a circuit breaker.
///
/// It is intentionally transport-neutral: adapters translate status codes,
/// Retry-After headers, and provider errors into [GlobeTileSourceException].
/// The decorator never assumes HTTP, performs no connectivity detection, and
/// does not own credentials or provider-specific request construction.
class GlobeResilientRasterTileSource implements GlobeRasterTileSource {
  GlobeResilientRasterTileSource({
    required this.source,
    this.retryPolicy = const GlobeTileSourceRetryPolicy(),
    this.failureClassifier = _defaultFailureClassifier,
    GlobeTileSourceCircuitBreaker? circuitBreaker,
    Future<void> Function(Duration delay)? wait,
  })  : circuitBreaker =
            circuitBreaker ?? GlobeTileSourceCircuitBreaker(),
        _wait = wait ?? _defaultWait {
    retryPolicy.validate();
  }

  final GlobeRasterTileSource source;
  final GlobeTileSourceRetryPolicy retryPolicy;
  final GlobeTileSourceFailureClassifier failureClassifier;
  final GlobeTileSourceCircuitBreaker circuitBreaker;
  final Future<void> Function(Duration delay) _wait;

  static bool _defaultFailureClassifier(Object error) =>
      error is GlobeTileSourceException && error.retryable;

  static Future<void> _defaultWait(Duration delay) =>
      Future<void>.delayed(delay);

  @override
  GlobeTileSourceMetadata get metadata => source.metadata;

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async {
    Object? lastError;
    StackTrace? lastStackTrace;

    for (var attempt = 1; attempt <= retryPolicy.maxAttempts; attempt++) {
      final permit = circuitBreaker.beforeRequest(metadata.id);
      try {
        final bytes = await source.loadTile(request);
        circuitBreaker.recordSuccess(permit);
        return bytes;
      } catch (error, stackTrace) {
        final retryable = failureClassifier(error);
        final sourceFailure = error is GlobeTileSourceException
            ? GlobeTileSourceException(
                error.message,
                retryable: retryable,
                retryAfter: error.retryAfter,
                statusCode: error.statusCode,
                cause: error.cause ?? error,
              )
            : GlobeTileSourceException(
                error.toString(),
                retryable: retryable,
                cause: error,
              );
        lastError = sourceFailure;
        lastStackTrace = stackTrace;
        if (!retryable) {
          circuitBreaker.recordNonRetryableFailure(permit);
          Error.throwWithStackTrace(sourceFailure, stackTrace);
        }

        circuitBreaker.recordRetryableFailure(permit);
        if (attempt == retryPolicy.maxAttempts) break;

        final retryAfter = sourceFailure.retryAfter;
        final delay = retryPolicy.delayBeforeRetry(
          attempt,
          retryAfter: retryAfter,
        );
        if (delay > Duration.zero) await _wait(delay);
      }
    }

    Error.throwWithStackTrace(lastError!, lastStackTrace!);
  }
}
