import 'dart:async';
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
    if (schemaVersion < 0) {
      throw ArgumentError.value(
        schemaVersion,
        'schemaVersion',
        'Must not be negative.',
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
        namespace.contains(r'\')) {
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
  final Map<String, Future<void>> _keyTails = {};
  Completer<void>? _clearGate;

  /// Serializes operations for the same key without blocking unrelated tiles.
  Future<T> _serializeKey<T>(
    String key,
    Future<T> Function() operation,
  ) async {
    final clearGate = _clearGate;
    if (clearGate != null) await clearGate.future;
    final previous = _keyTails[key] ?? Future<void>.value();
    final result = previous.then<T>((_) => operation());
    final tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    _keyTails[key] = tail;
    tail.whenComplete(() {
      if (identical(_keyTails[key], tail)) _keyTails.remove(key);
    });
    return result;
  }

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
  Future<GlobeTileLoadResult?> readTileEntry(String key) {
    final storageKey = _storageKey(key);
    return _serializeKey(storageKey, () async {
        final hot = await memoryCache?.readTileEntry(storageKey);
        if (hot != null) return hot;

        final persisted = await store.read(storageKey);
        if (persisted == null) return null;
        if (persisted.schemaVersion > currentSchemaVersion) return null;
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
      });
    }

    @override
    Future<void> write(String key, Uint8List bytes) async {
      await writeTileEntry(key, GlobeTileLoadResult(bytes: bytes));
    }

    @override
    Future<void> writeTileEntry(String key, GlobeTileLoadResult result) {
      final storageKey = _storageKey(key);
      return _serializeKey(storageKey, () async {
      final entry = GlobePersistentTileCacheEntry(
        key: storageKey,
        bytes: result.bytes,
        schemaVersion: currentSchemaVersion,
        createdAt: DateTime.now().toUtc(),
        provenance: result.provenance,
      );
      await store.writeAtomically(entry);
      await memoryCache?.writeTileEntry(storageKey, result);
    });
  }

  /// Removes an entry from durable storage and the optional hot tier.
  Future<bool> remove(String key) {
    final storageKey = _storageKey(key);
    return _serializeKey(storageKey, () async {
        final removed = await store.remove(storageKey);
        final hotRemoved = await memoryCache?.remove(storageKey) ?? false;
        return removed || hotRemoved;
    });
  }

  /// Clears only this cache namespace from durable and hot storage.
  Future<int> clear() async {
    final activeClear = _clearGate;
    if (activeClear != null) await activeClear.future;
    final gate = Completer<void>();
    _clearGate = gate;
    try {
      await Future.wait<void>(_keyTails.values);
      final prefix = '$namespace/';
      final removed = await store.clearNamespace(prefix);
      await memoryCache?.removeNamespace(prefix);
      return removed;
    } finally {
      if (identical(_clearGate, gate)) _clearGate = null;
      gate.complete();
    }
  }
}
