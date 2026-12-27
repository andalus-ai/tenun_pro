import 'dart:async';

import 'globe_tiles.dart';

/// Live request limits for one raster tile source.
///
/// Applications can derive these values from connectivity, battery, data
/// saver, provider quotas, or user preferences. Tenun does not inspect the
/// platform network state itself.
class GlobeOfflineTilePackRequestPolicy {
  const GlobeOfflineTilePackRequestPolicy({
    this.maxConcurrentRequests = 4,
    this.minimumRequestInterval = Duration.zero,
  });

  final int maxConcurrentRequests;
  final Duration minimumRequestInterval;

  void validate() {
    if (maxConcurrentRequests <= 0) {
      throw ArgumentError.value(
        maxConcurrentRequests,
        'maxConcurrentRequests',
        'Must be positive.',
      );
    }
    if (minimumRequestInterval.isNegative) {
      throw ArgumentError.value(
        minimumRequestInterval,
        'minimumRequestInterval',
        'Cannot be negative.',
      );
    }
  }
}

/// Coordinates source requests across managers when they share an instance.
///
/// The source key is normally [GlobeTileSourceMetadata.id]. Implementations
/// may be backed by an app-wide scheduler or a distributed service; this
/// package provides an in-memory FIFO implementation for one Dart isolate.
abstract interface class GlobeOfflineTilePackRequestCoordinator {
  Future<T> schedule<T>({
    required String sourceId,
    required GlobeOfflineTilePackRequestPolicy Function(String sourceId)
        policy,
    required Future<T> Function() request,
  });
}

/// FIFO, per-source request coordination with concurrency and rate limits.
///
/// Share one instance between tile-pack managers to enforce limits across
/// packs. Policy is read again before each queued request starts, so an
/// application can adapt limits while work is waiting (for example, after a
/// connectivity or data-saver change). Already-running requests are not
/// forcibly interrupted when a limit is reduced.
class GlobeOfflineTilePackInMemoryRequestCoordinator
    implements GlobeOfflineTilePackRequestCoordinator {
  final Map<String, _SourceRequestQueue> _sources = {};

  @override
  Future<T> schedule<T>({
    required String sourceId,
    required GlobeOfflineTilePackRequestPolicy Function(String sourceId)
        policy,
    required Future<T> Function() request,
  }) {
    if (sourceId.trim().isEmpty) {
      throw ArgumentError.value(sourceId, 'sourceId', 'Must not be empty.');
    }
    final queue = _sources.putIfAbsent(sourceId, _SourceRequestQueue.new);
    final result = Completer<T>();
    queue.jobs.add(
      _QueuedSourceRequest<T>(
        policy: policy,
        request: request,
        complete: result.complete,
        completeError: result.completeError,
        sourceId: sourceId,
      ),
    );
    _pump(sourceId, queue);
    return result.future;
  }

  void _pump(String sourceId, _SourceRequestQueue queue) {
    if (queue.pumping) return;
    queue.pumping = true;
    unawaited(() async {
      try {
        while (queue.jobs.isNotEmpty) {
          final next = queue.jobs.first;
          final currentPolicy = next.policy(sourceId);
          currentPolicy.validate();
          if (queue.active >= currentPolicy.maxConcurrentRequests) return;

          final now = DateTime.now();
          final nextAllowedAt = queue.lastStartedAt == null
              ? now
              : queue.lastStartedAt!.add(
                  currentPolicy.minimumRequestInterval,
                );
          final wait = nextAllowedAt.difference(now);
          if (wait > Duration.zero) {
            await Future<void>.delayed(wait);
            // Re-read the live policy after waiting; it may have changed.
            continue;
          }

          queue.jobs.removeAt(0);
          queue.active++;
          queue.lastStartedAt = DateTime.now();
          unawaited(_execute(queue, next));
        }
      } finally {
        queue.pumping = false;
        if (queue.jobs.isNotEmpty &&
            queue.active <
                queue.jobs.first.policy(sourceId).maxConcurrentRequests) {
          _pump(sourceId, queue);
        } else if (queue.jobs.isEmpty && queue.active == 0) {
          _sources.remove(sourceId);
        }
      }
    }());
  }

  Future<void> _execute(
    _SourceRequestQueue queue,
    _QueuedSourceRequest<dynamic> job,
  ) async {
    try {
      final value = await job.request();
      job.complete(value);
    } catch (error, stackTrace) {
      job.completeError(error, stackTrace);
    } finally {
      queue.active--;
      // The source id is captured by the queued job's policy closure context
      // at scheduling time; the caller passes it through this private field.
      _pump(job.sourceId, queue);
    }
  }
}

class _SourceRequestQueue {
  final List<_QueuedSourceRequest<dynamic>> jobs = [];
  int active = 0;
  bool pumping = false;
  DateTime? lastStartedAt;
}

class _QueuedSourceRequest<T> {
  _QueuedSourceRequest({
    required this.policy,
    required this.request,
    required this.complete,
    required this.completeError,
    required this.sourceId,
  });

  final GlobeOfflineTilePackRequestPolicy Function(String sourceId) policy;
  final Future<T> Function() request;
  final void Function(T value) complete;
  final void Function(Object error, StackTrace stackTrace) completeError;

  final String sourceId;
}

/// Deterministic exponential retry delay for tile acquisition.
///
/// The default initial delay is zero to preserve the manager's historical
/// immediate-retry behavior. Set a positive delay to apply exponential
/// backoff. Jitter, server Retry-After handling, and retry classification stay
/// application-controlled at the source adapter boundary.
class GlobeOfflineTilePackRetryBackoff {
  const GlobeOfflineTilePackRetryBackoff({
    this.initialDelay = Duration.zero,
    this.multiplier = 2,
    this.maximumDelay = const Duration(seconds: 30),
  });

  final Duration initialDelay;
  final double multiplier;
  final Duration maximumDelay;

  void validate() {
    if (initialDelay.isNegative ||
        maximumDelay.isNegative ||
        maximumDelay < initialDelay ||
        !multiplier.isFinite ||
        multiplier < 1) {
      throw ArgumentError('Invalid offline tile-pack retry backoff policy.');
    }
  }

  /// Returns the delay before retry [retryNumber], starting at one.
  Duration delayBeforeRetry(int retryNumber) {
    validate();
    if (retryNumber <= 0) {
      throw ArgumentError.value(retryNumber, 'retryNumber', 'Must be positive.');
    }
    if (initialDelay == Duration.zero) return Duration.zero;
    var micros = initialDelay.inMicroseconds.toDouble();
    for (var i = 1; i < retryNumber && micros < maximumDelay.inMicroseconds; i++) {
      micros = (micros * multiplier).clamp(
        0,
        maximumDelay.inMicroseconds.toDouble(),
      ).toDouble();
    }
    return Duration(microseconds: micros.floor());
  }
}
