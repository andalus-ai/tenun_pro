import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _Payloads implements GlobeSharedTilePayloadStore {
  final Map<String, Map<String, GlobeSharedTilePayloadReference>> refs = {};

  @override
  Future<void> writeReference(GlobeSharedTilePayloadReference reference) async {
    refs.putIfAbsent(reference.ownerId, () => {})[reference.payloadKey] =
        reference.copy();
  }

  @override
  Future<GlobeSharedTilePayloadReference?> readReference(
    String ownerId,
    String payloadKey,
  ) async => refs[ownerId]?[payloadKey]?.copy();

  @override
  Future<bool> removeReference(String ownerId, String payloadKey) async {
    final removed = refs[ownerId]?.remove(payloadKey) != null;
    if (refs[ownerId]?.isEmpty ?? false) refs.remove(ownerId);
    return removed;
  }

  @override
  Future<List<String>> listPayloadKeys(String ownerId) async =>
      List.unmodifiable(refs[ownerId]?.keys ?? const <String>[]);

  @override
  Future<int> removeOwner(String ownerId) async {
    final count = refs.remove(ownerId)?.length ?? 0;
    return count;
  }

  @override
  Future<List<String>> listOwners(String ownerPrefix) async =>
      refs.keys.where((owner) => owner.startsWith(ownerPrefix)).toList();
}

class _Metadata implements GlobeOfflineTilePackMetadataStore {
  final Map<String, GlobeOfflineTilePackManifest> manifests = {};

  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) async {
    manifests[manifest.packId] = manifest;
  }

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) async =>
      manifests[packId];

  @override
  Future<List<GlobeOfflineTilePackManifest>> listManifests() async =>
      List.unmodifiable(manifests.values);

  @override
  Future<void> deletePackMetadata(String packId) async {
    manifests.remove(packId);
  }
}

void main() {
  test('dry run reports stale, missing, and orphan references without mutation',
      () async {
    const tile = GlobeTileCoordinate(zoom: 0, x: 0, y: 0);
    final metadata = _Metadata();
    final payloads = _Payloads();
    final packs = GlobeSharedPayloadOfflineTilePackStore(
      metadata: metadata,
      payloads: payloads,
    );
    final manifest = GlobeOfflineTilePackManifest(
      packId: 'known',
      sourceId: 'source',
      sourceName: 'Source',
      attribution: 'Attribution',
      region: const GlobeTileRegion(
        west: -180,
        south: -85,
        east: 180,
        north: 85,
      ),
      minZoom: 0,
      maxZoom: 0,
      tiles: const [tile],
      createdAt: DateTime.utc(2026),
    );
    await metadata.saveManifest(manifest);
    await payloads.writeReference(GlobeSharedTilePayloadReference(
      ownerId: 'offline-pack:known',
      payloadKey: 'source/0/1/0',
      bytes: Uint8List.fromList([1]),
    ));
    await payloads.writeReference(GlobeSharedTilePayloadReference(
      ownerId: 'offline-pack:deleted',
      payloadKey: 'source/0/0/0',
      bytes: Uint8List.fromList([2]),
    ));

    final reconciler = GlobeSharedTilePayloadReconciler(
      metadata: metadata,
      payloads: payloads,
      packs: packs,
    );
    final report = await reconciler.reconcile();

    expect(report.dryRun, isTrue);
    expect(report.staleReferences, hasLength(1));
    expect(report.missingReferences, hasLength(1));
    expect(report.orphanPackIds, ['deleted']);
    expect(await payloads.listPayloadKeys('offline-pack:known'),
        ['source/0/1/0']);
    expect(await payloads.listPayloadKeys('offline-pack:deleted'),
        ['source/0/0/0']);
  });

  test('apply removes stale references but preserves orphan owners by default',
      () async {
    const tile = GlobeTileCoordinate(zoom: 0, x: 0, y: 0);
    final metadata = _Metadata();
    final payloads = _Payloads();
    final packs = GlobeSharedPayloadOfflineTilePackStore(
      metadata: metadata,
      payloads: payloads,
    );
    await metadata.saveManifest(GlobeOfflineTilePackManifest(
      packId: 'known',
      sourceId: 'source',
      sourceName: 'Source',
      attribution: 'Attribution',
      region: const GlobeTileRegion(
        west: -180,
        south: -85,
        east: 180,
        north: 85,
      ),
      minZoom: 0,
      maxZoom: 0,
      tiles: const [tile],
      createdAt: DateTime.utc(2026),
    ));
    await payloads.writeReference(GlobeSharedTilePayloadReference(
      ownerId: 'offline-pack:known',
      payloadKey: 'source/0/1/0',
      bytes: Uint8List.fromList([1]),
    ));
    await payloads.writeReference(GlobeSharedTilePayloadReference(
      ownerId: 'offline-pack:orphan',
      payloadKey: 'source/0/0/0',
      bytes: Uint8List.fromList([2]),
    ));

    final report = await GlobeSharedTilePayloadReconciler(
      metadata: metadata,
      payloads: payloads,
      packs: packs,
    ).reconcile(dryRun: false);

    expect(report.referencesRemoved, 1);
    expect(report.orphanOwnersRemoved, 0);
    expect(await payloads.listPayloadKeys('offline-pack:known'), isEmpty);
    expect(await payloads.listPayloadKeys('offline-pack:orphan'),
        ['source/0/0/0']);
  });

  test('explicit orphan cleanup removes owner references', () async {
    final metadata = _Metadata();
    final payloads = _Payloads();
    final packs = GlobeSharedPayloadOfflineTilePackStore(
      metadata: metadata,
      payloads: payloads,
    );
    await payloads.writeReference(GlobeSharedTilePayloadReference(
      ownerId: 'offline-pack:orphan',
      payloadKey: 'source/0/0/0',
      bytes: Uint8List.fromList([2]),
    ));

    final report = await GlobeSharedTilePayloadReconciler(
      metadata: metadata,
      payloads: payloads,
      packs: packs,
    ).reconcile(dryRun: false, removeOrphanedPackOwners: true);

    expect(report.orphanOwnersRemoved, 1);
    expect(await payloads.listOwners('offline-pack:'), isEmpty);
  });
}
