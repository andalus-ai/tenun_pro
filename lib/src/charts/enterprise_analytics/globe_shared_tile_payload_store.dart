import 'dart:async';
import 'dart:typed_data';

import 'globe_offline_tile_pack.dart';
import 'globe_persistent_tile_cache.dart';

/// One owner-specific reference to a deduplicated encoded tile payload.
///
/// The payload bytes are shared by [payloadKey]; schema and provenance
/// metadata belong to the reference, not to the shared byte object.
class GlobeSharedTilePayloadReference {
  GlobeSharedTilePayloadReference({
    required this.ownerId,
    required this.payloadKey,
    required Uint8List bytes,
    this.schemaVersion,
    this.createdAt,
    this.provenance,
  }) : bytes = Uint8List.fromList(bytes) {
    if (ownerId.trim().isEmpty || payloadKey.trim().isEmpty) {
      throw ArgumentError('Owner and payload keys must not be empty.');
    }
  }

  final String ownerId;
  final String payloadKey;
  final Uint8List bytes;
  final int? schemaVersion;
  final DateTime? createdAt;
  final GlobeTileProvenance? provenance;

  GlobeSharedTilePayloadReference copy() => GlobeSharedTilePayloadReference(
        ownerId: ownerId,
        payloadKey: payloadKey,
        bytes: bytes,
        schemaVersion: schemaVersion,
        createdAt: createdAt,
        provenance: provenance,
      );
}

/// Deduplicating payload backend shared by persistent cache and offline packs.
///
/// A backend stores bytes once per [payloadKey] and maintains independent
/// owner references. Replacing one owner/payload reference must be atomic.
/// If two owners write different bytes for the same payload key, the backend
/// must reject the
/// collision rather than silently serving one owner's content to the other.
/// Removing an owner/reference may reclaim bytes only after the last reference
/// is released. Implementations own transactions and cross-process locking.
abstract interface class GlobeSharedTilePayloadStore {
  Future<void> writeReference(GlobeSharedTilePayloadReference reference);

  Future<GlobeSharedTilePayloadReference?> readReference(
    String ownerId,
    String payloadKey,
  );

  Future<bool> removeReference(String ownerId, String payloadKey);

  Future<List<String>> listPayloadKeys(String ownerId);

  Future<int> removeOwner(String ownerId);

  /// Enumerates owner ids by prefix for namespace-scoped cache cleanup.
  Future<List<String>> listOwners(String ownerPrefix);
}

/// Optional metadata-only persistence boundary for offline pack manifests.
///
/// Tile bytes are deliberately absent: [GlobeSharedPayloadOfflineTilePackStore]
/// keeps them in [GlobeSharedTilePayloadStore].
abstract interface class GlobeOfflineTilePackMetadataStore {
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest);

  Future<GlobeOfflineTilePackManifest?> readManifest(String packId);

  Future<List<GlobeOfflineTilePackManifest>> listManifests();

  Future<void> deletePackMetadata(String packId);
}

/// Persistent cache adapter backed by shared, deduplicated tile payloads.
///
/// Cache entries and offline-pack tiles can point at the same payload key.
/// Cache ownership is per cache key, so clearing a cache namespace releases
/// only its own references and never deletes an offline pack's reference.
class GlobeSharedPayloadTileCacheStore
    implements GlobePersistentTileCacheStore {
  GlobeSharedPayloadTileCacheStore({
    required this.payloads,
    this.payloadKeyResolver,
  });

  final GlobeSharedTilePayloadStore payloads;

  /// Overrides the default source-id/XYZ-coordinate identity mapping.
  /// Include style, pixel ratio, or other byte-affecting variants when they
  /// are not already represented by the source id.
  final String Function(String key)? payloadKeyResolver;

  String _owner(String key) => 'tile-cache-entry:$key';

  String _payloadKey(String key) {
    final resolved = payloadKeyResolver?.call(key);
    if (resolved != null) {
      if (resolved.trim().isEmpty) {
        throw ArgumentError.value(resolved, 'payloadKeyResolver');
      }
      return resolved;
    }
    final parts = key.split('/');
    if (parts.length < 5 ||
        int.tryParse(parts[parts.length - 3]) == null ||
        int.tryParse(parts[parts.length - 2]) == null ||
        int.tryParse(parts.last) == null) {
      throw ArgumentError.value(
        key,
        'key',
        'Expected namespace/sourceId/zoom/x/y cache key.',
      );
    }
    return parts.skip(1).join('/');
  }

  @override
  Future<GlobePersistentTileCacheEntry?> read(String key) async {
    final reference = await payloads.readReference(
      _owner(key),
      _payloadKey(key),
    );
    if (reference == null) return null;
    final schemaVersion = reference.schemaVersion;
    final createdAt = reference.createdAt;
    if (schemaVersion == null || createdAt == null) {
      throw StateError('Shared cache reference is missing cache metadata.');
    }
    return GlobePersistentTileCacheEntry(
      key: key,
      bytes: reference.bytes,
      schemaVersion: schemaVersion,
      createdAt: createdAt,
      provenance: reference.provenance,
    );
  }

  @override
  Future<void> writeAtomically(GlobePersistentTileCacheEntry entry) =>
      payloads.writeReference(
        GlobeSharedTilePayloadReference(
          ownerId: _owner(entry.key),
          payloadKey: _payloadKey(entry.key),
          bytes: entry.bytes,
          schemaVersion: entry.schemaVersion,
          createdAt: entry.createdAt,
          provenance: entry.provenance,
        ),
      );

  @override
  Future<bool> remove(String key) =>
      payloads.removeReference(_owner(key), _payloadKey(key));

  @override
  Future<int> clearNamespace(String namespacePrefix) async {
    final owners = await payloads.listOwners(
      'tile-cache-entry:$namespacePrefix',
    );
    var removed = 0;
    for (final owner in owners) {
      removed += await payloads.removeOwner(owner);
    }
    return removed;
  }
}

/// Offline-pack store adapter whose tile bytes are shared with persistent
/// raster cache entries. Pack manifests remain independently persisted.
///
/// The metadata store must make manifest replacement durable. Payload
/// references are written atomically per tile. Pack deletion is idempotent
/// but spans metadata and payload-reference operations; adapters requiring a
/// single cross-record transaction should implement both SPIs over one
/// transactional database.
class GlobeSharedPayloadOfflineTilePackStore
    implements
        GlobeOfflineTilePackCatalog,
        GlobeOfflineTilePackAtomicWriter,
        GlobeOfflineTilePackTileReconciler,
        GlobeOfflineTilePackOperationCoordinator {
  GlobeSharedPayloadOfflineTilePackStore({
    required this.metadata,
    required this.payloads,
  });

  final GlobeOfflineTilePackMetadataStore metadata;
  final GlobeSharedTilePayloadStore payloads;
  final Map<String, Future<void>> _packTails = {};

  /// In-process FIFO coordination. A backend needing cross-instance or
  /// cross-process exclusion must provide that guarantee at its own layer.
  @override
  Future<T> runExclusive<T>(
    String packId,
    Future<T> Function() operation,
  ) async {
    if (packId.trim().isEmpty) {
      throw ArgumentError.value(packId, 'packId', 'Must not be empty.');
    }
    final previous = _packTails[packId] ?? Future<void>.value();
    final gate = Completer<void>();
    _packTails[packId] = gate.future;
    await previous;
    try {
      return await operation();
    } finally {
      gate.complete();
      if (identical(_packTails[packId], gate.future)) {
        _packTails.remove(packId);
      }
    }
  }

  String _owner(String packId) => 'offline-pack:$packId';

  String _payloadKey(String sourceId, GlobeTileCoordinate coordinate) =>
      '$sourceId/${coordinate.zoom}/${coordinate.x}/${coordinate.y}';

  Future<GlobeOfflineTilePackManifest> _manifest(String packId) async {
    final manifest = await metadata.readManifest(packId);
    if (manifest == null) {
      throw StateError('Offline tile pack "$packId" does not exist.');
    }
    return manifest;
  }

  @override
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest) =>
      metadata.saveManifest(manifest);

  @override
  Future<GlobeOfflineTilePackManifest?> readManifest(String packId) =>
      metadata.readManifest(packId);

  @override
  Future<List<GlobeOfflineTilePackManifest>> listManifests() =>
      metadata.listManifests();

  @override
  Future<void> writeTile(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) async {
    final manifest = await _manifest(packId);
    if (!manifest.tiles.contains(coordinate)) {
      throw ArgumentError.value(
        coordinate,
        'coordinate',
        'Tile is not part of the offline pack manifest.',
      );
    }
    await payloads.writeReference(
      GlobeSharedTilePayloadReference(
        ownerId: _owner(packId),
        payloadKey: _payloadKey(manifest.sourceId, coordinate),
        bytes: bytes,
      ),
    );
  }

  @override
  Future<void> writeTileAtomically(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  ) => writeTile(packId, coordinate, bytes);

  @override
  Future<Uint8List?> readTile(
    String packId,
    GlobeTileCoordinate coordinate,
  ) async {
    final manifest = await metadata.readManifest(packId);
    if (manifest == null || !manifest.tiles.contains(coordinate)) return null;
    final reference = await payloads.readReference(
      _owner(packId),
      _payloadKey(manifest.sourceId, coordinate),
    );
    return reference == null ? null : Uint8List.fromList(reference.bytes);
  }

  @override
  Future<void> deletePack(String packId) async {
    await metadata.deletePackMetadata(packId);
    await payloads.removeOwner(_owner(packId));
  }

  @override
  Future<int> removeUnreferencedTiles(
    String packId,
    Set<GlobeTileCoordinate> retainedTiles,
  ) async {
    final manifest = await _manifest(packId);
    final retained = retainedTiles
        .map((tile) => _payloadKey(manifest.sourceId, tile))
        .toSet();
    final existing = await payloads.listPayloadKeys(_owner(packId));
    var removed = 0;
    for (final key in existing) {
      if (!retained.contains(key) &&
          await payloads.removeReference(_owner(packId), key)) {
        removed++;
      }
    }
    return removed;
  }
}
