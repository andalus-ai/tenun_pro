import 'globe_offline_tile_pack.dart';
import 'globe_tiles.dart';
import 'globe_shared_tile_payload_store.dart';

/// A payload reference that is present but is not part of its pack manifest.
class GlobeSharedTilePayloadStaleReference {
  const GlobeSharedTilePayloadStaleReference({
    required this.packId,
    required this.payloadKey,
  });

  final String packId;
  final String payloadKey;
}

/// A manifest tile whose shared payload reference is missing.
class GlobeSharedTilePayloadMissingReference {
  const GlobeSharedTilePayloadMissingReference({
    required this.packId,
    required this.payloadKey,
  });

  final String packId;
  final String payloadKey;
}

/// A point-in-time reconciliation result. Counts describe references, not
/// physical payload bytes; a payload may remain alive through other owners.
class GlobeSharedTilePayloadReconciliationReport {
  const GlobeSharedTilePayloadReconciliationReport({
    required this.manifestsScanned,
    required this.packOwnersScanned,
    required this.staleReferences,
    required this.missingReferences,
    required this.orphanPackIds,
    required this.referencesRemoved,
    required this.orphanOwnersRemoved,
    required this.dryRun,
  });

  final int manifestsScanned;
  final int packOwnersScanned;
  final List<GlobeSharedTilePayloadStaleReference> staleReferences;
  final List<GlobeSharedTilePayloadMissingReference> missingReferences;
  final List<String> orphanPackIds;
  final int referencesRemoved;
  final int orphanOwnersRemoved;
  final bool dryRun;

  bool get isConsistent =>
      staleReferences.isEmpty &&
      missingReferences.isEmpty &&
      orphanPackIds.isEmpty;
}

/// Reconciles shared offline-pack references against durable pack manifests.
///
/// The default is a read-only dry run. Applying a plan removes only stale
/// references belonging to known manifests. Unknown pack owners are retained
/// unless [removeOrphanedPackOwners] is explicitly enabled. Active packs are
/// never changed when the store exposes [GlobeOfflineTilePackUseRegistry].
///
/// This is deliberately a pack-owner reconciler: cache owners are not judged
/// against pack manifests and are never enumerated or modified here. Payload
/// bytes are reclaimed by the backend only after their final owner reference
/// is removed. The adapter remains responsible for atomic reference updates
/// and cross-process coordination.
class GlobeSharedTilePayloadReconciler {
  GlobeSharedTilePayloadReconciler({
    required this.metadata,
    required this.payloads,
    required this.packs,
  });

  final GlobeOfflineTilePackMetadataStore metadata;
  final GlobeSharedTilePayloadStore payloads;
  final GlobeOfflineTilePackOperationCoordinator packs;

  String _owner(String packId) => 'offline-pack:$packId';

  String _payloadKey(
    String sourceId,
    GlobeTileCoordinate coordinate,
  ) => '$sourceId/${coordinate.zoom}/${coordinate.x}/${coordinate.y}';

  /// [dryRun] defaults to true so inspection never mutates storage.
  ///
  /// Orphan owners are only removed when [removeOrphanedPackOwners] is true.
  /// If the store implements [GlobeOfflineTilePackUseRegistry], active packs
  /// are protected during both stale-reference cleanup and orphan removal.
  Future<GlobeSharedTilePayloadReconciliationReport> reconcile({
    bool dryRun = true,
    bool removeOrphanedPackOwners = false,
  }) async {
    final manifests = await metadata.listManifests();
    final manifestById = {for (final manifest in manifests) manifest.packId: manifest};
    final owners = await payloads.listOwners('offline-pack:');
    final orphanIds = owners
        .map((owner) => owner.substring('offline-pack:'.length))
        .where((id) => !manifestById.containsKey(id))
        .toSet()
        .toList()
      ..sort();

    final stale = <GlobeSharedTilePayloadStaleReference>[];
    final missing = <GlobeSharedTilePayloadMissingReference>[];
    var removed = 0;
    var orphanOwnersRemoved = 0;

    for (final manifest in manifests) {
      final owner = _owner(manifest.packId);
      final expected = manifest.tiles
          .map((tile) => _payloadKey(manifest.sourceId, tile))
          .toSet();
      final actual = await payloads.listPayloadKeys(owner);
      final staleKeys = actual.where((key) => !expected.contains(key)).toList()
        ..sort();

      for (final key in staleKeys) {
        stale.add(GlobeSharedTilePayloadStaleReference(
          packId: manifest.packId,
          payloadKey: key,
        ));
      }
      for (final tile in manifest.tiles) {
        final key = _payloadKey(manifest.sourceId, tile);
        if (await payloads.readReference(owner, key) == null) {
          missing.add(GlobeSharedTilePayloadMissingReference(
            packId: manifest.packId,
            payloadKey: key,
          ));
        }
      }

      if (!dryRun && staleKeys.isNotEmpty) {
        await packs.runExclusive(manifest.packId, () async {
          final useRegistry = packs is GlobeOfflineTilePackUseRegistry
              ? packs as GlobeOfflineTilePackUseRegistry
              : null;
          if (useRegistry != null &&
              await useRegistry.isPackInUse(manifest.packId)) {
            return;
          }
          // Re-read under the pack lock: a concurrent plan replacement may
          // have made a previously stale key valid since the dry-run scan.
          final current = await metadata.readManifest(manifest.packId);
          if (current == null) return;
          final retained = current.tiles
              .map((tile) => _payloadKey(current.sourceId, tile))
              .toSet();
          final currentKeys = await payloads.listPayloadKeys(owner);
          for (final key in currentKeys) {
            if (!retained.contains(key) &&
                await payloads.removeReference(owner, key)) {
              removed++;
            }
          }
        });
      }
    }

    if (!dryRun && removeOrphanedPackOwners) {
      for (final packId in orphanIds) {
        await packs.runExclusive(packId, () async {
          final useRegistry = packs is GlobeOfflineTilePackUseRegistry
              ? packs as GlobeOfflineTilePackUseRegistry
              : null;
          if (useRegistry != null && await useRegistry.isPackInUse(packId)) {
            return;
          }
          // A pack may have been recreated after the initial owner scan.
          if (await metadata.readManifest(packId) != null) return;
          orphanOwnersRemoved += await payloads.removeOwner(_owner(packId));
        });
      }
    }

    return GlobeSharedTilePayloadReconciliationReport(
      manifestsScanned: manifests.length,
      packOwnersScanned: owners.length,
      staleReferences: List.unmodifiable(stale),
      missingReferences: List.unmodifiable(missing),
      orphanPackIds: List.unmodifiable(orphanIds),
      referencesRemoved: removed,
      orphanOwnersRemoved: orphanOwnersRemoved,
      dryRun: dryRun,
    );
  }
}
