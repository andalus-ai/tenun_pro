import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

class _MaintenanceStore implements GlobeSharedTilePayloadMaintenanceStore {
  final Map<String, Map<String, GlobeSharedTilePayloadReference>> references = {};
  final Map<String, Uint8List> payloads = {};

  @override
  Future<void> writeReference(GlobeSharedTilePayloadReference reference) async {
    final existing = payloads[reference.payloadKey];
    if (existing != null && !_same(existing, reference.bytes)) {
      throw StateError('Payload collision.');
    }
    payloads[reference.payloadKey] = Uint8List.fromList(reference.bytes);
    references.putIfAbsent(reference.ownerId, () => {})[reference.payloadKey] =
        reference.copy();
  }

  @override
  Future<GlobeSharedTilePayloadReference?> readReference(
    String ownerId,
    String payloadKey,
  ) async => references[ownerId]?[payloadKey]?.copy();

  @override
  Future<bool> removeReference(String ownerId, String payloadKey) async {
    final removed = references[ownerId]?.remove(payloadKey) != null;
    if (references[ownerId]?.isEmpty ?? false) references.remove(ownerId);
    if (removed && !(references.values.any((items) => items.containsKey(payloadKey)))) {
      payloads.remove(payloadKey);
    }
    return removed;
  }

  @override
  Future<List<String>> listPayloadKeys(String ownerId) async =>
      List.unmodifiable(references[ownerId]?.keys ?? const <String>[]);

  @override
  Future<int> removeOwner(String ownerId) async {
    final keys = references.remove(ownerId)?.keys.toList() ?? <String>[];
    for (final key in keys) {
      if (!references.values.any((items) => items.containsKey(key))) {
        payloads.remove(key);
      }
    }
    return keys.length;
  }

  @override
  Future<List<String>> listOwners(String ownerPrefix) async =>
      references.keys.where((owner) => owner.startsWith(ownerPrefix)).toList();

  @override
  Future<List<String>> listAllPayloadKeys() async =>
      List.unmodifiable(payloads.keys);

  @override
  Future<List<String>> listAllOwners() async =>
      List.unmodifiable(references.keys);

  @override
  Future<List<String>> listOwnersForPayload(String payloadKey) async =>
      references.entries
          .where((entry) => entry.value.containsKey(payloadKey))
          .map((entry) => entry.key)
          .toList();

  @override
  Future<Uint8List?> readPayload(String payloadKey) async {
    final value = payloads[payloadKey];
    return value == null ? null : Uint8List.fromList(value);
  }

  @override
  Future<GlobeSharedTilePayloadGarbageCollectionResult>
      collectUnreferencedPayloads({
    bool dryRun = true,
    int? maxPayloads,
  }) async {
    final candidates = payloads.keys
        .where((key) => !references.values.any((owner) => owner.containsKey(key)))
        .toList()
      ..sort();
    final selected = maxPayloads == null
        ? candidates
        : candidates.take(maxPayloads).toList();
    var bytes = 0;
    for (final key in selected) {
      bytes += payloads[key]!.length;
      if (!dryRun) {
        // Recheck ownership immediately before deleting, as a real adapter
        // must do atomically inside its storage transaction.
        if (!references.values.any((owner) => owner.containsKey(key))) {
          payloads.remove(key);
        }
      }
    }
    return GlobeSharedTilePayloadGarbageCollectionResult(
      candidates: selected.length,
      removed: dryRun ? 0 : selected.length,
      bytesRemoved: dryRun ? 0 : bytes,
      dryRun: dryRun,
    );
  }

  bool _same(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _TestDigest implements GlobeSharedTilePayloadDigest {
  @override
  String get algorithm => 'test-sum';

  @override
  String digest(Uint8List bytes) =>
      bytes.fold<int>(0, (sum, value) => sum + value).toRadixString(16);
}

void main() {
  group('shared tile payload maintenance', () {
    test('audits unique bytes and repeated owner-reference bytes', () async {
      final store = _MaintenanceStore();
      final shared = Uint8List.fromList([1, 2, 3]);
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:a',
        payloadKey: 'provider/0/0/0',
        bytes: shared,
      ));
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'offline-pack:p',
        payloadKey: 'provider/0/0/0',
        bytes: shared,
      ));
      store.payloads['orphaned-physical'] = Uint8List.fromList([4, 5]);

      final report = await GlobeSharedTilePayloadMaintenance(
        store: store,
        digest: _TestDigest(),
      ).audit();

      expect(report.payloadCount, 2);
      expect(report.ownerReferenceCount, 2);
      expect(report.uniquePayloadBytes, 5);
      expect(report.referencedBytes, 6);
      expect(report.unreferencedPayloadCount, 1);
      expect(report.unreferencedPayloadBytes, 2);
      expect(report.inconsistentEntries, isEmpty);
    });

    test('detects owner references whose physical payload is missing', () async {
      final store = _MaintenanceStore();
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:broken',
        payloadKey: 'missing',
        bytes: Uint8List.fromList([8]),
      ));
      store.payloads.remove('missing');

      final report = await GlobeSharedTilePayloadMaintenance(
        store: store,
        digest: _TestDigest(),
      ).audit();

      expect(report.inconsistentEntries, hasLength(1));
      expect(report.inconsistentEntries.single.missingPayload, isTrue);
      expect(report.ownerReferenceCount, 1);
    });

    test('garbage collection is dry-run by default and bounded when applied',
        () async {
      final store = _MaintenanceStore();
      store.payloads['orphan-a'] = Uint8List.fromList([1, 2]);
      store.payloads['orphan-b'] = Uint8List.fromList([3]);
      await store.writeReference(GlobeSharedTilePayloadReference(
        ownerId: 'cache:live',
        payloadKey: 'live',
        bytes: Uint8List.fromList([9]),
      ));
      final maintenance = GlobeSharedTilePayloadMaintenance(
        store: store,
        digest: _TestDigest(),
      );

      final preview = await maintenance.collect();
      expect(preview.candidates, 2);
      expect(preview.removed, 0);
      expect(store.payloads, hasLength(3));

      final applied = await maintenance.collect(
        dryRun: false,
        maxPayloads: 1,
      );
      expect(applied.candidates, 1);
      expect(applied.removed, 1);
      expect(applied.bytesRemoved, 2);
      expect(store.payloads.keys, contains('live'));
      expect(store.payloads, hasLength(2));
    });
  });
}
