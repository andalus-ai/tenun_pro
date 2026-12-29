import 'dart:typed_data';

import 'globe_tiles.dart';

/// Durable representation of one encoded raster tile cache entry.
///
/// [schemaVersion] versions Tenun's serialized metadata contract, not the
/// tile image format. Adapters should persist bytes and metadata atomically.
class GlobePersistentTileCacheEntry {
  GlobePersistentTileCacheEntry({
    required this.key,
    required Uint8List bytes,
    required this.schemaVersion,
    required this.createdAt,
    this.provenance,
  }) : bytes = Uint8List.fromList(bytes) {
    if (key.trim().isEmpty) {
      throw ArgumentError.value(key, 'key', 'Must not be empty.');
    }
    if (schemaVersion <= 0) {
      throw ArgumentError.value(
        schemaVersion,
        'schemaVersion',
        'Must be positive.',
      );
    }
  }

  final String key;
  final Uint8List bytes;
  final int schemaVersion;
  final DateTime createdAt;
  final GlobeTileProvenance? provenance;

  GlobePersistentTileCacheEntry copy() => GlobePersistentTileCacheEntry(
        key: key,
        bytes: bytes,
        schemaVersion: schemaVersion,
        createdAt: createdAt,
        provenance: provenance,
      );
}

/// Storage SPI for durable encoded tile entries.
///
/// Implementations own database/filesystem transactions, encryption, quota,
/// compaction, and cross-process coordination. [writeAtomically] must replace
/// the complete entry (bytes and metadata) or leave the previous entry intact.
/// Methods must be safe when called concurrently by multiple cache instances
/// sharing the same backing store.
abstract interface class GlobePersistentTileCacheStore {
  Future<GlobePersistentTileCacheEntry?> read(String key);

  Future<void> writeAtomically(GlobePersistentTileCacheEntry entry);

  Future<bool> remove(String key);

  /// Removes every entry whose key begins with [namespacePrefix].
  ///
  /// The operation must not remove entries belonging to another namespace.
  Future<int> clearNamespace(String namespacePrefix);
}

/// Persistent implementation of [GlobeTileProvenanceCache].
///
/// This class owns no files, database handles, locks, or background work.
/// Supply a durable [GlobePersistentTileCacheStore] adapter. An optional
/// [memoryCache] provides a bounded hot tier; persistent storage remains the
/// source of truth and is written before the hot tier is updated.
///
/// Cache keys are isolated by [namespace], so independent applications,
/// environments, or provider configurations can share one store safely.
/// The namespace should change when tile bytes are no longer compatible (for
/// example, when style, pixel ratio, or provider configuration changes).
class GlobePersistentTileCache implements GlobeTileProvenanceCache {
  GlobePersistentTileCache({
    required this.store,
    required this.namespace,
    this.memoryCache,
  }) {
    if (namespace.trim().isEmpty ||
        namespace.contains('/') ||
        namespace.contains('\\')) {
      throw ArgumentError.value(
        namespace,
        'namespace',
        'Must be non-empty and must not contain path separators.',
      );
    }
  }

  static const int currentSchemaVersion = 1;

  final GlobePersistentTileCacheStore store;
  final String namespace;
  final GlobeMemoryTileCache? memoryCache;

  String _storageKey(String key) {
    if (key.trim().isEmpty) {
      throw ArgumentError.value(key, 'key', 'Must not be empty.');
    }
    return '$namespace/$key';
  }

  @override
  Future<Uint8List?> read(String key) async =>
      (await readTileEntry(key))?.bytes;

  @override
  Future<GlobeTileLoadResult?> readTileEntry(String key) async {
    final storageKey = _storageKey(key);
    final hot = await memoryCache?.readTileEntry(storageKey);
    if (hot != null) return hot;

    final persisted = await store.read(storageKey);
    if (persisted == null) return null;

    // Never reinterpret a newer schema. Keep it intact so an older app does
    // not destroy data written by a newer app; treat it as a cache miss.
    if (persisted.schemaVersion > currentSchemaVersion) return null;

    // Older entries are known to be incompatible with this schema. Remove
    // them and fetch a fresh tile rather than guessing at metadata semantics.
    if (persisted.schemaVersion < currentSchemaVersion) {
      await store.remove(storageKey);
      return null;
    }

    if (persisted.key != storageKey) {
      throw StateError('Persistent tile cache returned a mismatched key.');
    }
    final result = GlobeTileLoadResult(
      bytes: persisted.bytes,
      provenance: persisted.provenance,
    );
    await memoryCache?.writeTileEntry(storageKey, result);
    return result.copy();
  }

  @override
  Future<void> write(String key, Uint8List bytes) async {
    await writeTileEntry(key, GlobeTileLoadResult(bytes: bytes));
  }

  @override
  Future<void> writeTileEntry(String key, GlobeTileLoadResult result) async {
    final storageKey = _storageKey(key);
    final entry = GlobePersistentTileCacheEntry(
      key: storageKey,
      bytes: result.bytes,
      schemaVersion: currentSchemaVersion,
      createdAt: DateTime.now().toUtc(),
      provenance: result.provenance,
    );
    // The durable commit must succeed before the hot tier can advertise it.
    await store.writeAtomically(entry);
    await memoryCache?.writeTileEntry(storageKey, result);
  }

  /// Removes an entry from durable storage and the optional hot tier.
  Future<bool> remove(String key) async {
    final storageKey = _storageKey(key);
    final removed = await store.remove(storageKey);
    await memoryCache?.remove(storageKey);
    return removed;
  }

  /// Clears only this cache namespace from durable and hot storage.
  Future<int> clear() async {
    final prefix = '$namespace/';
    final removed = await store.clearNamespace(prefix);
    await memoryCache?.clear();
    return removed;
  }
}
