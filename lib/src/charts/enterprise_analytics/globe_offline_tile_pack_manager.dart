import 'dart:async';
import 'dart:typed_data';

import 'globe_offline_tile_pack.dart';
import 'globe_offline_tile_pack_scheduling.dart';
import 'globe_tile_source_resilience.dart';
import 'globe_tiles.dart';

/// Raised when a durable journal checkpoint cannot be committed.
class GlobeOfflineTilePackJournalWriteException implements Exception {
  const GlobeOfflineTilePackJournalWriteException(this.cause);

  final Object cause;

  @override
  String toString() => 'Failed to persist offline tile-pack journal: $cause';
}

/// Cooperative cancellation signal for an offline tile-pack operation.
class GlobeOfflineTilePackCancellation {
  bool _isCancelled = false;

  bool get isCancelled => _isCancelled;

  void cancel() {
    _isCancelled = true;
  }
}

/// Cooperative pause/resume control for one offline-pack download.
///
/// Pausing is cooperative: an in-flight source request may finish, but its
/// payload is not committed until the control is resumed. Cancellation wakes
/// paused workers and terminates the operation.
class GlobeOfflineTilePackDownloadControl
    extends GlobeOfflineTilePackCancellation {
  bool _isPaused = false;
  Completer<void>? _resumeSignal;

  bool get isPaused => _isPaused;

  void pause() {
    if (isCancelled || _isPaused) return;
    _isPaused = true;
    _resumeSignal = Completer<void>();
  }

  void resume() {
    if (!_isPaused) return;
    _isPaused = false;
    final signal = _resumeSignal;
    _resumeSignal = null;
    if (signal != null && !signal.isCompleted) signal.complete();
  }

  @override
  void cancel() {
    super.cancel();
    resume();
  }

  Future<void> waitUntilResumed() async {
    while (_isPaused && !isCancelled) {
      final signal = _resumeSignal;
      if (signal == null) return;
      await signal.future;
    }
  }
}

/// Current counters emitted by [GlobeOfflineTilePackManager].
class GlobeOfflineTilePackProgress {
  const GlobeOfflineTilePackProgress({
    required this.totalTiles,
    required this.completedTiles,
    required this.downloadedTiles,
    required this.reusedTiles,
    required this.failedTiles,
    this.corruptTiles = 0,
    required this.bytesStored,
  });

  final int totalTiles;
  final int completedTiles;
  final int downloadedTiles;
  final int reusedTiles;
  final int failedTiles;
  final int corruptTiles;
  final int bytesStored;

  double get fraction =>
      totalTiles == 0 ? 1 : completedTiles / totalTiles;
}

/// Terminal outcome of a tile-pack acquisition.
enum GlobeOfflineTilePackDownloadStatus {
  completed,
  completedWithErrors,
  cancelled,
}

/// Summary of a pack acquisition attempt. Failed coordinates can be retried
/// by calling the manager again with the same manifest and store.
class GlobeOfflineTilePackDownloadResult {
  GlobeOfflineTilePackDownloadResult({
    required this.status,
    required this.totalTiles,
    required this.downloadedTiles,
    required this.reusedTiles,
    required this.corruptTiles,
    required this.bytesStored,
    required Map<GlobeTileCoordinate, Object> failures,
    this.prunedTiles = 0,
    this.recoveredFromJournal = false,
  }) : failures = Map.unmodifiable(failures);

  final GlobeOfflineTilePackDownloadStatus status;
  final int totalTiles;
  final int downloadedTiles;
  final int reusedTiles;
  final int corruptTiles;
  final int bytesStored;
  final int prunedTiles;
  final Map<GlobeTileCoordinate, Object> failures;

  /// True when a matching non-terminal durable journal was reconciled.
  final bool recoveredFromJournal;

  int get failedTiles => failures.length;
  bool get isComplete => status == GlobeOfflineTilePackDownloadStatus.completed;
}

/// Downloads a planned pack through the existing source/repository boundary.
///
/// Resume is store-driven: tiles already present in [GlobeOfflineTilePackStore]
/// are reused and are not fetched again. Tile payloads are committed before a
/// tile is counted as completed. No credentials, HTTP client, filesystem, or
/// database implementation is introduced here.
class GlobeOfflineTilePackManager {
  GlobeOfflineTilePackManager({
    required this.repository,
    required this.store,
    this.digest,
    this.requestCoordinator,
  });

  final GlobeTileRepository repository;
  final GlobeOfflineTilePackStore store;
  final GlobeOfflineTilePackDigest? digest;
  final GlobeOfflineTilePackRequestCoordinator? requestCoordinator;

  /// Acquires [manifest], serializing against other operations when the
  /// store implements [GlobeOfflineTilePackOperationCoordinator].
  ///
  /// Legacy stores remain supported; those adapters must coordinate deletion
  /// and downloads themselves.
  Future<GlobeOfflineTilePackDownloadResult> download({
    required GlobeOfflineTilePackManifest manifest,
    int maxConcurrentDownloads = 4,
    int maxRetries = 2,
    int? maxBytes,
    GlobeOfflineTilePackCancellation? cancellation,
    GlobeOfflineTilePackDownloadControl? control,
    int Function(GlobeTileCoordinate tile)? priority,
    GlobeOfflineTilePackRequestPolicy Function(String sourceId)? requestPolicy,
    GlobeOfflineTilePackRetryBackoff retryBackoff =
        const GlobeOfflineTilePackRetryBackoff(),
    void Function(GlobeOfflineTilePackProgress progress)? onProgress,
  }) {
    final candidate = store;
    if (candidate is GlobeOfflineTilePackOperationCoordinator) {
      return candidate.runExclusive(
        manifest.packId,
        () => _downloadUnlocked(
          manifest: manifest,
          maxConcurrentDownloads: maxConcurrentDownloads,
          maxRetries: maxRetries,
          maxBytes: maxBytes,
          cancellation: cancellation,
          control: control,
          priority: priority,
          requestPolicy: requestPolicy,
          retryBackoff: retryBackoff,
          onProgress: onProgress,
        ),
      );
    }
    return _downloadUnlocked(
      manifest: manifest,
      maxConcurrentDownloads: maxConcurrentDownloads,
      maxRetries: maxRetries,
      maxBytes: maxBytes,
      cancellation: cancellation,
      control: control,
      priority: priority,
      requestPolicy: requestPolicy,
      retryBackoff: retryBackoff,
      onProgress: onProgress,
    );
  }

  Future<GlobeOfflineTilePackDownloadResult> _downloadUnlocked({
    required GlobeOfflineTilePackManifest manifest,
    int maxConcurrentDownloads = 4,
    int maxRetries = 2,
    int? maxBytes,
    GlobeOfflineTilePackCancellation? cancellation,
    GlobeOfflineTilePackDownloadControl? control,
    int Function(GlobeTileCoordinate tile)? priority,
    GlobeOfflineTilePackRequestPolicy Function(String sourceId)? requestPolicy,
    required GlobeOfflineTilePackRetryBackoff retryBackoff,
    void Function(GlobeOfflineTilePackProgress progress)? onProgress,
  }) {
    final candidate = store;
    if (candidate is GlobeOfflineTilePackOperationCoordinator) {
      return candidate.runExclusive(
        manifest.packId,
        () => _downloadUnlocked(
          manifest: manifest,
          maxConcurrentDownloads: maxConcurrentDownloads,
          maxRetries: maxRetries,
          maxBytes: maxBytes,
          cancellation: cancellation,
          onProgress: onProgress,
        ),
      );
    }
    return _downloadUnlocked(
      manifest: manifest,
      maxConcurrentDownloads: maxConcurrentDownloads,
      maxRetries: maxRetries,
      maxBytes: maxBytes,
      cancellation: cancellation,
      onProgress: onProgress,
    );
  }

  Future<GlobeOfflineTilePackDownloadResult> _downloadUnlocked({
    required GlobeOfflineTilePackManifest manifest,
    int maxConcurrentDownloads = 4,
    int maxRetries = 2,
    int? maxBytes,
    GlobeOfflineTilePackCancellation? cancellation,
    void Function(GlobeOfflineTilePackProgress progress)? onProgress,
  }) async {
    if (maxConcurrentDownloads <= 0) {
      throw ArgumentError.value(
        maxConcurrentDownloads,
        'maxConcurrentDownloads',
        'Must be positive.',
      );
    }
    retryBackoff.validate();
    if (maxRetries < 0) {
      throw ArgumentError.value(maxRetries, 'maxRetries', 'Cannot be negative.');
    }
    if (maxBytes != null && maxBytes < 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'Cannot be negative.');
    }
    if (cancellation != null && control != null && cancellation != control) {
      throw ArgumentError('Pass either cancellation or control, not both.');
    }
    final operationControl = control ?? cancellation;

    final journalStore = store is GlobeOfflineTilePackJournalStore
        ? store as GlobeOfflineTilePackJournalStore
        : null;
    final previousJournal = await journalStore?.readJournal(manifest.packId);
    final recoveredFromJournal = previousJournal != null &&
        previousJournal.matches(manifest) &&
        previousJournal.status != GlobeOfflineTilePackJournalStatus.completed;

    final source = repository.source.metadata;
    if (source.id != manifest.sourceId) {
      throw ArgumentError(
        'Manifest source "${manifest.sourceId}" does not match repository '
        'source "${source.id}".',
      );
    }
    if (manifest.scheme != source.scheme ||
        manifest.minZoom < source.minZoom ||
        manifest.maxZoom > source.maxZoom) {
      throw ArgumentError('Manifest zoom range is not supported by this source.');
    }
    if (maxBytes != null &&
        manifest.estimatedBytes != null &&
        manifest.estimatedBytes! > maxBytes) {
      throw StateError(
        'Estimated pack size (${manifest.estimatedBytes} bytes) exceeds '
        'the configured quota ($maxBytes bytes).',
      );
    }

    if (manifest.integrity.isNotEmpty && digest == null) {
      throw StateError('This manifest requires a digest implementation.');
    }
    if (manifest.integrity.any((item) => item.algorithm != digest?.algorithm)) {
      throw ArgumentError('Manifest digest algorithm does not match the verifier.');
    }

    // Verify existing payloads before reuse; corrupt bytes are reacquired.
    final pending = <GlobeTileCoordinate>[];
    var reused = 0;
    var corrupt = 0;
    var bytesStored = 0;
    final committedTiles = <GlobeTileCoordinate>{};
    for (final tile in manifest.tiles) {
      final existing = await store.readTile(manifest.packId, tile);
      if (existing == null) {
        pending.add(tile);
      } else {
        final expected = manifest.integrityFor(tile);
        if (expected != null && digest!.digest(existing) != expected.digest) {
          corrupt++;
          pending.add(tile);
        } else {
          reused++;
          committedTiles.add(tile);
          bytesStored += existing.lengthInBytes;
        }
      }
    }
    if (priority != null) {
      final originalOrder = <GlobeTileCoordinate, int>{
        for (var i = 0; i < pending.length; i++) pending[i]: i,
      };
      final priorityByTile = <GlobeTileCoordinate, int>{
        for (final tile in pending) tile: priority(tile),
      };
      pending.sort((a, b) {
        final order = priorityByTile[a]!.compareTo(priorityByTile[b]!);
        return order != 0
            ? order
            : originalOrder[a]!.compareTo(originalOrder[b]!);
      });
    }
    if (maxBytes != null && bytesStored > maxBytes) {
      throw StateError(
        'Existing pack data ($bytesStored bytes) exceeds the configured '
        'quota ($maxBytes bytes).',
      );
    }

    await store.saveManifest(manifest);

    // A pack id may be reused for a revised plan. Remove payloads no longer
    // referenced by the newly committed manifest when the adapter can
    // enumerate its stored tile keys. Saving the manifest first makes a crash
    // leave only harmless unreferenced bytes, never a manifest missing tiles.
    var prunedTiles = 0;
    final candidate = store;
    if (candidate is GlobeOfflineTilePackTileReconciler) {
      prunedTiles = await candidate.removeUnreferencedTiles(
        manifest.packId,
        manifest.tiles.toSet(),
      );
    }

    // The payload store remains authoritative. Seed the journal from the
    // verified inventory so a crash between a tile commit and its checkpoint
    // is repaired by the next reconciliation pass.
    Future<void> journalTail = Future<void>.value();
    Future<void> persistJournal(GlobeOfflineTilePackJournalStatus status) {
      if (journalStore == null) return Future<void>.value();
      journalTail = journalTail.then((_) async {
        try {
          await journalStore.writeJournal(
            GlobeOfflineTilePackJournal(
              manifest: manifest,
              status: status,
              committedTiles: committedTiles,
              updatedAt: DateTime.now().toUtc(),
            ),
          );
        } catch (error) {
          throw GlobeOfflineTilePackJournalWriteException(error);
        }
      });
      return journalTail;
    }

    await persistJournal(GlobeOfflineTilePackJournalStatus.inProgress);
    var downloaded = 0;
    var completed = reused;
    var nextIndex = 0;
    var quotaReached = false;
    final failures = <GlobeTileCoordinate, Object>{};
    final token = operationControl ?? GlobeOfflineTilePackCancellation();

    void emitProgress() {
      onProgress?.call(
        GlobeOfflineTilePackProgress(
          totalTiles: manifest.tileCount,
          completedTiles: completed,
          downloadedTiles: downloaded,
          reusedTiles: reused,
          failedTiles: failures.length,
          corruptTiles: corrupt,
          bytesStored: bytesStored,
        ),
      );
    }

    emitProgress();

    Future<void> worker() async {
      while (!token.isCancelled && !quotaReached) {
        if (control != null) await control.waitUntilResumed();
        if (token.isCancelled || quotaReached) return;
        if (nextIndex >= pending.length) return;
        final tile = pending[nextIndex++];
        Object? lastError;
        var stored = false;

        for (var attempt = 0; attempt <= maxRetries; attempt++) {
          if (token.isCancelled || quotaReached) break;
          try {
            final coordinator = requestCoordinator;
            final bytes = coordinator == null
                ? await repository.getTile(tile)
                : await coordinator.schedule<Uint8List?>(
                    sourceId: source.id,
                    policy: requestPolicy ??
                        (_) => GlobeOfflineTilePackRequestPolicy(
                              maxConcurrentRequests: maxConcurrentDownloads,
                            ),
                    request: () => repository.getTile(tile),
                  );
            if (token.isCancelled) break;
            if (control != null) await control.waitUntilResumed();
            if (token.isCancelled) break;
            if (quotaReached) {
              lastError = StateError('The configured storage quota was reached.');
              break;
            }
            if (bytes == null || bytes.isEmpty) {
              throw StateError('Tile source returned no payload for $tile.');
            }
            final expected = manifest.integrityFor(tile);
            if (expected != null && digest!.digest(bytes) != expected.digest) {
              throw StateError('Downloaded tile failed digest verification.');
            }
            final nextBytes = bytesStored + bytes.lengthInBytes;
            if (maxBytes != null && nextBytes > maxBytes) {
              quotaReached = true;
              throw StateError(
                'Tile $tile would exceed the configured storage quota '
                '($maxBytes bytes).',
              );
            }

            // Dart executes this reservation without an async suspension, so
            // concurrent workers cannot reserve the same remaining capacity.
            bytesStored = nextBytes;
            try {
              final candidate = store;
              if (candidate is GlobeOfflineTilePackAtomicWriter) {
                await candidate.writeTileAtomically(
                  manifest.packId,
                  tile,
                  bytes,
                );
              } else {
                await store.writeTile(manifest.packId, tile, bytes);
              }
            } catch (_) {
              bytesStored -= bytes.lengthInBytes;
              rethrow;
            }
            committedTiles.add(tile);
            await persistJournal(GlobeOfflineTilePackJournalStatus.inProgress);
            downloaded++;
            completed++;
            stored = true;
            emitProgress();
            break;
          } catch (error) {
            if (error is GlobeOfflineTilePackJournalWriteException) rethrow;
            lastError = error;
            if (error is GlobeTileSourceCircuitOpenException ||
                (error is GlobeTileSourceException && !error.retryable) ||
                quotaReached ||
                attempt == maxRetries) {
              break;
            }
            final delay = retryBackoff.delayBeforeRetry(attempt + 1);
            if (delay > Duration.zero) {
              await Future<void>.delayed(delay);
            }
          }
        }

        if (!stored && lastError != null) {
          failures[tile] = lastError;
          emitProgress();
        }
      }
    }

    final workerCount = pending.length < maxConcurrentDownloads
        ? pending.length
        : maxConcurrentDownloads;
    await Future.wait(List.generate(workerCount, (_) => worker()));

    if (quotaReached && !token.isCancelled) {
      final quotaError = StateError(
        'The configured storage quota ($maxBytes bytes) was reached.',
      );
      for (final tile in pending.skip(nextIndex)) {
        failures.putIfAbsent(tile, () => quotaError);
      }
      emitProgress();
    }

    final status = token.isCancelled
        ? GlobeOfflineTilePackDownloadStatus.cancelled
        : failures.isNotEmpty || quotaReached
            ? GlobeOfflineTilePackDownloadStatus.completedWithErrors
            : GlobeOfflineTilePackDownloadStatus.completed;

    final journalStatus = switch (status) {
      GlobeOfflineTilePackDownloadStatus.completed =>
        GlobeOfflineTilePackJournalStatus.completed,
      GlobeOfflineTilePackDownloadStatus.completedWithErrors =>
        GlobeOfflineTilePackJournalStatus.incomplete,
      GlobeOfflineTilePackDownloadStatus.cancelled =>
        GlobeOfflineTilePackJournalStatus.cancelled,
    };
    await persistJournal(journalStatus);

    return GlobeOfflineTilePackDownloadResult(
      status: status,
      totalTiles: manifest.tileCount,
      downloadedTiles: downloaded,
      reusedTiles: reused,
      corruptTiles: corrupt,
      bytesStored: bytesStored,
      failures: failures,
      prunedTiles: prunedTiles,
      recoveredFromJournal: recoveredFromJournal,
    );
  }
}
