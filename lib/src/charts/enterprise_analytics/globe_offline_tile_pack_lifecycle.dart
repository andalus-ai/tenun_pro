import 'globe_offline_tile_pack.dart';

/// Availability of the payloads described by a saved manifest.
enum GlobeOfflineTilePackAvailability { missing, partial, complete, corrupt }

/// A point-in-time inventory of one offline tile pack.
class GlobeOfflineTilePackInspection {
  const GlobeOfflineTilePackInspection({
    required this.manifest,
    required this.availability,
    required this.presentTiles,
    required this.missingTiles,
    this.corruptTiles = 0,
    required this.encodedBytes,
  });

  final GlobeOfflineTilePackManifest manifest;
  final GlobeOfflineTilePackAvailability availability;
  final int presentTiles;
  final int missingTiles;
  final int corruptTiles;
  final int encodedBytes;

  int get totalTiles => manifest.tileCount;
  double get fractionAvailable =>
      totalTiles == 0 ? 1 : presentTiles / totalTiles;
}

/// Outcome of a best-effort quota eviction pass.
class GlobeOfflineTilePackEvictionResult {
  const GlobeOfflineTilePackEvictionResult({
    required this.maxBytes,
    required this.bytesBefore,
    required this.bytesAfter,
    required this.evictedPackIds,
    required this.protectedPackIds,
  });

  final int maxBytes;
  final int bytesBefore;
  final int bytesAfter;
  final List<String> evictedPackIds;
  final List<String> protectedPackIds;

  bool get quotaMet => bytesAfter <= maxBytes;
  int get bytesEvicted => bytesBefore - bytesAfter;
}

/// Application-facing listing, inspection, and deletion operations.
///
/// Inspection reads every manifest tile and is therefore O(tile count) in
/// storage operations. It verifies checksums only when a matching digest
/// implementation is supplied; it does not decode image payloads.
class GlobeOfflineTilePackLifecycle {
  const GlobeOfflineTilePackLifecycle(this.store, {this.digest});

  final GlobeOfflineTilePackStore store;
  final GlobeOfflineTilePackDigest? digest;

  /// Lists manifests when the store implements [GlobeOfflineTilePackCatalog].
  ///
  /// Legacy stores implementing only [GlobeOfflineTilePackStore] can still
  /// inspect or delete a pack by id, but cannot enumerate all packs.
  Future<List<GlobeOfflineTilePackManifest>> listPacks() async {
    final candidate = store;
    if (candidate is! GlobeOfflineTilePackCatalog) {
      throw UnsupportedError(
        'This tile-pack store does not support manifest enumeration.',
      );
    }
    final manifests = await candidate.listManifests();
    final result = List<GlobeOfflineTilePackManifest>.of(manifests)
      ..sort((a, b) {
        final createdOrder = b.createdAt.compareTo(a.createdAt);
        return createdOrder != 0
            ? createdOrder
            : a.packId.compareTo(b.packId);
      });
    return List.unmodifiable(result);
  }

  /// Returns null when [packId] has no saved manifest.
  ///
  /// The operation is serialized with acquisition/deletion only when the store
  /// implements [GlobeOfflineTilePackOperationCoordinator]. The result remains
  /// a point-in-time snapshot after the lock is released.
  Future<GlobeOfflineTilePackInspection?> inspectPack(String packId) {
    final candidate = store;
    if (candidate is GlobeOfflineTilePackOperationCoordinator) {
      return candidate.runExclusive(packId, () => _inspectUnlocked(packId));
    }
    return _inspectUnlocked(packId);
  }

  Future<GlobeOfflineTilePackInspection?> _inspectUnlocked(String packId) async {
    final manifest = await store.readManifest(packId);
    if (manifest == null) return null;

    var present = 0;
    var missing = 0;
    var corrupt = 0;
    var bytes = 0;
    for (final tile in manifest.tiles) {
      final payload = await store.readTile(packId, tile);
      if (payload == null || payload.isEmpty) {
        missing++;
      } else {
        final expected = manifest.integrityFor(tile);
        if (expected != null) {
          if (digest == null || digest!.algorithm != expected.algorithm) {
            throw StateError('A matching digest implementation is required.');
          }
          if (digest!.digest(payload) != expected.digest) {
            corrupt++;
            continue;
          }
        }
        present++;
        bytes += payload.lengthInBytes;
      }
    }

    final unavailable = missing + corrupt;
    final availability = present == 0 && corrupt > 0 && missing == 0
        ? GlobeOfflineTilePackAvailability.corrupt
        : unavailable == manifest.tileCount
            ? GlobeOfflineTilePackAvailability.missing
            : unavailable == 0
                ? GlobeOfflineTilePackAvailability.complete
                : GlobeOfflineTilePackAvailability.partial;

    return GlobeOfflineTilePackInspection(
      manifest: manifest,
      availability: availability,
      presentTiles: present,
      missingTiles: missing,
      corruptTiles: corrupt,
      encodedBytes: bytes,
    );
  }

  /// Updates whether a pack is protected from automatic quota eviction.
  ///
  /// Requires [GlobeOfflineTilePackRetentionStore]. Pinning is advisory metadata
  /// for this lifecycle API; adapters should persist it with the pack index.
  Future<void> setPinned(String packId, bool pinned) async {
    final candidate = store;
    if (candidate is! GlobeOfflineTilePackRetentionStore) {
      throw UnsupportedError('This store does not support pack retention metadata.');
    }
    Future<void> update() async {
      final current = await candidate.readRetention(packId);
      await candidate.writeRetention(
        packId,
        GlobeOfflineTilePackRetention(
          isPinned: pinned,
          lastAccessedAt: current?.lastAccessedAt,
        ),
      );
    }

    final coordinator = store;
    if (coordinator is GlobeOfflineTilePackOperationCoordinator) {
      await coordinator.runExclusive(packId, update);
    } else {
      await update();
    }
  }

  /// Records application-level use for least-recently-used eviction.
  Future<void> recordAccess(String packId, {DateTime? accessedAt}) async {
    final candidate = store;
    if (candidate is! GlobeOfflineTilePackRetentionStore) {
      throw UnsupportedError('This store does not support pack retention metadata.');
    }
    Future<void> update() async {
      final current = await candidate.readRetention(packId);
      await candidate.writeRetention(
        packId,
        GlobeOfflineTilePackRetention(
          isPinned: current?.isPinned ?? false,
          lastAccessedAt: accessedAt ?? DateTime.now().toUtc(),
        ),
      );
    }

    final coordinator = store;
    if (coordinator is GlobeOfflineTilePackOperationCoordinator) {
      await coordinator.runExclusive(packId, update);
    } else {
      await update();
    }
  }

  /// Evicts least-recently-used packs until [maxBytes] is met or no safe
  /// candidates remain. Requires catalog support to inventory pack sizes.
  ///
  /// Pinned, explicitly protected, and currently-used packs are never deleted.
  /// Stores without retention metadata fall back to manifest creation time.
  /// If a use registry is absent, the application must ensure that no active
  /// reader holds tile leases before calling this method.
  Future<GlobeOfflineTilePackEvictionResult> evictToQuota({
    required int maxBytes,
    Set<String> protectedPackIds = const {},
  }) async {
    if (maxBytes < 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'Cannot be negative.');
    }
    final catalog = store;
    if (catalog is! GlobeOfflineTilePackCatalog) {
      throw UnsupportedError('Quota eviction requires pack catalog support.');
    }

    final manifests = await catalog.listManifests();
    final inspections = <String, GlobeOfflineTilePackInspection>{};
    final accessTimes = <String, DateTime>{};
    final pinned = <String>{};
    var totalBytes = 0;
    for (final manifest in manifests) {
      final inspection = await inspectPack(manifest.packId);
      if (inspection == null) continue;
      inspections[manifest.packId] = inspection;
      totalBytes += inspection.encodedBytes;
      final retentionStore = store;
      final retention = retentionStore is GlobeOfflineTilePackRetentionStore
          ? await retentionStore.readRetention(manifest.packId)
          : null;
      if (retention?.isPinned ?? false) pinned.add(manifest.packId);
      accessTimes[manifest.packId] =
          retention?.lastAccessedAt ?? manifest.createdAt;
    }

    final bytesBefore = totalBytes;
    final inUse = <String>{};
    final registry = store;
    if (registry is GlobeOfflineTilePackUseRegistry) {
      for (final packId in inspections.keys) {
        if (await registry.isPackInUse(packId)) inUse.add(packId);
      }
    }
    final candidates = inspections.keys
        .where((id) =>
            !pinned.contains(id) &&
            !protectedPackIds.contains(id) &&
            !inUse.contains(id))
        .toList()
      ..sort((a, b) {
        final order = accessTimes[a]!.compareTo(accessTimes[b]!);
        return order != 0 ? order : a.compareTo(b);
      });
    final evicted = <String>[];
    for (final packId in candidates) {
      if (totalBytes <= maxBytes) break;
      final coordinator = store;
      Future<bool> deleteIfUnused() async {
        final retentionStore = store;
        if (retentionStore is GlobeOfflineTilePackRetentionStore) {
          final latestRetention =
              await retentionStore.readRetention(packId);
          if (latestRetention?.isPinned ?? false) {
            pinned.add(packId);
            return false;
          }
        }
        final registry = store;
        if (registry is GlobeOfflineTilePackUseRegistry &&
            await registry.isPackInUse(packId)) {
          inUse.add(packId);
          return false;
        }
        final latest = await _inspectUnlocked(packId);
        if (latest == null) {
          totalBytes -= inspections[packId]?.encodedBytes ?? 0;
          return true;
        }
        await store.deletePack(packId);
        totalBytes -= latest.encodedBytes;
        return true;
      }

      final deleted = coordinator is GlobeOfflineTilePackOperationCoordinator
          ? await coordinator.runExclusive(packId, deleteIfUnused)
          : await deleteIfUnused();
      if (deleted) evicted.add(packId);
    }

    final remainingProtected = <String>{
      ...pinned,
      ...protectedPackIds,
      ...inUse,
    };
    return GlobeOfflineTilePackEvictionResult(
      maxBytes: maxBytes,
      bytesBefore: bytesBefore,
      bytesAfter: totalBytes,
      evictedPackIds: List.unmodifiable(evicted),
      protectedPackIds: List.unmodifiable(remainingProtected),
    );
  }

  /// Reads the durable acquisition checkpoint when supported by the store.
  ///
  /// A journal is advisory: callers should use [inspectPack] to verify actual
  /// payload availability, and a subsequent manager run reconciles the journal
  /// against stored bytes before resuming.
  Future<GlobeOfflineTilePackJournal?> readJournal(String packId) {
    final candidate = store;
    if (candidate is! GlobeOfflineTilePackJournalStore) {
      throw UnsupportedError(
        'This tile-pack store does not support durable operation journals.',
      );
    }
    return candidate.readJournal(packId);
  }

  /// Deletes the manifest and tile payloads through the store adapter.
  ///
  /// When the store implements [GlobeOfflineTilePackOperationCoordinator],
  /// deletion shares its per-pack exclusive lock with acquisition and
  /// inspection. Otherwise the application must coordinate these operations.
  Future<void> deletePack(String packId) {
    final candidate = store;
    if (candidate is GlobeOfflineTilePackOperationCoordinator) {
      return candidate.runExclusive(packId, () => store.deletePack(packId));
    }
    return store.deletePack(packId);
  }
}
