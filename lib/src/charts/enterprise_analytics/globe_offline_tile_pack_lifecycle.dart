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
