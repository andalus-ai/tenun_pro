import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _SharedPayloadStore implements GlobeSharedTilePayloadStore {
  final Map<String, Map<String, GlobeSharedTilePayloadReference>> references =
      {};
  final Map<String, Uint8List> payloads = {};

  @override
  Future<void> writeReference(GlobeSharedTilePayloadReference reference) async {
    final existing = payloads[reference.payloadKey];
    if (existing != null && !_same(existing, reference.bytes)) {
      throw StateError('Payload-key collision.');
    }
    payloads[reference.payloadKey] =
        Uint8List.fromList(reference.bytes);
    references.putIfAbsent(reference.ownerId, () => {})[reference.payloadKey] =
        reference.copy();
  }

  @override
  Future<GlobeSharedTilePayloadReference?> readReference(
    String ownerId,
    String payloadKey,
  ) async =>
      references[ownerId]?[payloadKey]?.copy();

  @override
  Future<bool> removeReference(String ownerId, String payloadKey) async {
    final removed = references[ownerId]?.remove(payloadKey);
    if (references[ownerId]?.isEmpty ?? false) references.remove(ownerId);
    if (removed == null) return false;
    _collect(payloadKey);
    return true;
  }

  @override
  Future<List<String>> listPayloadKeys(String ownerId) async =>
      List.unmodifiable(references[ownerId]?.keys ?? const <String>[]);

  @override
  Future<int> removeOwner(String ownerId) async {
    final keys = references.remove(ownerId)?.keys.toList() ?? <String>[];
    for (final key in keys) {
      _collect(key);
    }
    return keys.length;
  }

  @override
  Future<List<String>> listOwners(String ownerPrefix) async =>
      references.keys.where((key) => key.startsWith(ownerPrefix)).toList();

  void _collect(String key) {
    if (!references.values.any((owner) => owner.containsKey(key))) {
      payloads.remove(key);
    }
  }

  bool _same(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _PackMetadataStore implements GlobeOfflineTilePackMetadataStore {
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
  group('shared globe tile payload adapters', () {
    const tile = GlobeTileCoordinate(zoom: 0, x: 0, y: 0);

    GlobeOfflineTilePackManifest manifest(String packId) =>
        GlobeOfflineTilePackManifest(
          packId: packId,
          sourceId: 'provider',
          sourceName: 'Provider',
          attribution: 'Provider attribution',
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

    test('cache and offline pack share one payload without shared deletion', () async {
      final payloads = _SharedPayloadStore();
      final cacheStore = GlobeSharedPayloadTileCacheStore(payloads: payloads);
      final cache = GlobePersistentTileCache(
        store: cacheStore,
        namespace: 'basemap',
      );
      final metadata = _PackMetadataStore();
      final packStore = GlobeSharedPayloadOfflineTilePackStore(
        metadata: metadata,
        payloads: payloads,
      );
      final bytes = Uint8List.fromList([1, 2, 3]);

      await cache.write(
        'provider/0/0/0',
        bytes,
      );
      await packStore.saveManifest(manifest('region-pack'));
      await packStore.writeTile('region-pack', tile, bytes);

      expect(payloads.payloads, hasLength(1));
      expect(await packStore.readTile('region-pack', tile), bytes);
      expect(
        (await cache.read('provider/0/0/0')),
        bytes,
      );

      await packStore.deletePack('region-pack');
      expect(await packStore.readTile('region-pack', tile), isNull);
      expect(payloads.payloads, hasLength(1));
      expect(
        (await cache.read('provider/0/0/0')),
        bytes,
      );
    });

    test('offline pack adapter rejects coordinates outside its manifest', () async {
      final payloads = _SharedPayloadStore();
      final packStore = GlobeSharedPayloadOfflineTilePackStore(
        metadata: _PackMetadataStore(),
        payloads: payloads,
      );
      await packStore.saveManifest(manifest('bounded-pack'));
      const outside = GlobeTileCoordinate(zoom: 1, x: 0, y: 0);

      await expectLater(
        packStore.writeTile('bounded-pack', outside, Uint8List.fromList([1])),
        throwsArgumentError,
      );
      expect(await packStore.readTile('bounded-pack', outside), isNull);
      expect(payloads.payloads, isEmpty);
    });

    test('namespace clear releases only matching cache references', () async {
      final payloads = _SharedPayloadStore();
      final cacheStore = GlobeSharedPayloadTileCacheStore(payloads: payloads);
      await cacheStore.writeAtomically(
        GlobePersistentTileCacheEntry(
          key: 'production/provider/0/0/0',
          bytes: Uint8List.fromList([7]),
          schemaVersion: 1,
          createdAt: DateTime.utc(2026),
        ),
      );
      await cacheStore.writeAtomically(
        GlobePersistentTileCacheEntry(
          key: 'staging/provider/0/0/0',
          bytes: Uint8List.fromList([7]),
          schemaVersion: 1,
          createdAt: DateTime.utc(2026),
        ),
      );

      expect(await cacheStore.clearNamespace('production/'), 1);
      expect(
        await cacheStore.read('staging/provider/0/0/0'),
        isNotNull,
      );
      expect(payloads.payloads, hasLength(1));
    });

    test('pack operation coordinator serializes and releases after errors', () async {
      final payloads = _SharedPayloadStore();
      final packStore = GlobeSharedPayloadOfflineTilePackStore(
        metadata: _PackMetadataStore(),
        payloads: payloads,
      );
      final order = <String>[];
      final first = packStore.runExclusive('pack', () async {
        order.add('first-start');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        order.add('first-end');
        throw StateError('expected');
      });
      final second = packStore.runExclusive('pack', () async {
        order.add('second');
      });

      await expectLater(first, throwsStateError);
      await second;
      expect(order, ['first-start', 'first-end', 'second']);
    });

    test('rejects different bytes for an already shared payload key', () async {
      final payloads = _SharedPayloadStore();
      final cacheStore = GlobeSharedPayloadTileCacheStore(payloads: payloads);
      final first = GlobePersistentTileCacheEntry(
        key: 'cache/provider/0/0/0',
        bytes: Uint8List.fromList([1]),
        schemaVersion: 1,
        createdAt: DateTime.utc(2026),
      );
      await cacheStore.writeAtomically(first);

      await expectLater(
        cacheStore.writeAtomically(
          GlobePersistentTileCacheEntry(
            key: 'other/provider/0/0/0',
            bytes: Uint8List.fromList([2]),
            schemaVersion: 1,
            createdAt: DateTime.utc(2026),
          ),
        ),
        throwsStateError,
      );
    });
  });
}
