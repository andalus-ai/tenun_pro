import 'dart:typed_data';

import 'globe_shared_tile_payload_store.dart';

/// Digest implementation supplied by the host application.
///
/// Tenun intentionally does not select a cryptographic package. Production
/// adapters should use a collision-resistant algorithm such as SHA-256.
abstract interface class GlobeSharedTilePayloadDigest {
  String get algorithm;

  String digest(Uint8List bytes);
}

/// Optional maintenance capability for stores that can inspect the complete
/// payload namespace, including payloads that currently have no owners.
///
/// Implementations must make owner enumeration and payload reads consistent
/// enough for diagnostics, and must implement collection atomically with
/// reference creation/removal. In particular, a payload must never be deleted
/// if a new owner reference is committed before the collector's delete point.
abstract interface class GlobeSharedTilePayloadMaintenanceStore
    implements GlobeSharedTilePayloadStore {
  /// Enumerates every physical payload key in the store's managed namespace.
  Future<List<String>> listAllPayloadKeys();

  /// Enumerates every owner, including owners with missing physical payloads.
  Future<List<String>> listAllOwners();

  /// Enumerates owners that currently reference [payloadKey].
  Future<List<String>> listOwnersForPayload(String payloadKey);

  /// Reads the physical bytes, even if the payload has no owner references.
  Future<Uint8List?> readPayload(String payloadKey);

  /// Atomically removes payloads that have no references at collection time.
  ///
  /// [dryRun] reports eligible payloads without deleting them. Implementations
  /// must re-check reference counts within the same transaction/lock as
  /// deletion; a preceding diagnostic scan is not sufficient authorization.
  Future<GlobeSharedTilePayloadGarbageCollectionResult>
      collectUnreferencedPayloads({
    bool dryRun = true,
    int? maxPayloads,
  });
}

/// Result of a backend's atomic zero-reference collection pass.
class GlobeSharedTilePayloadGarbageCollectionResult {
  const GlobeSharedTilePayloadGarbageCollectionResult({
    required this.candidates,
    required this.removed,
    required this.bytesRemoved,
    required this.dryRun,
  });

  final int candidates;
  final int removed;
  final int bytesRemoved;
  final bool dryRun;
}

/// Integrity status for one deduplicated payload.
class GlobeSharedTilePayloadIntegrityEntry {
  const GlobeSharedTilePayloadIntegrityEntry({
    required this.payloadKey,
    required this.ownerCount,
    required this.byteLength,
    required this.digest,
    required this.consistentAcrossOwners,
    required this.missingPayload,
  });

  final String payloadKey;
  final int ownerCount;
  final int byteLength;
  final String digest;
  final bool consistentAcrossOwners;
  final bool missingPayload;
}

/// Point-in-time accounting and integrity snapshot.
///
/// [uniquePayloadBytes] counts each physical payload once.
/// [referencedBytes] counts the payload length once per owner reference.
/// [unreferencedPayloadBytes] counts physical payloads with no owners.
class GlobeSharedTilePayloadAuditReport {
  const GlobeSharedTilePayloadAuditReport({
    required this.payloadCount,
    required this.ownerReferenceCount,
    required this.uniquePayloadBytes,
    required this.referencedBytes,
    required this.unreferencedPayloadCount,
    required this.unreferencedPayloadBytes,
    required this.entries,
    required this.digestAlgorithm,
  });

  final int payloadCount;
  final int ownerReferenceCount;
  final int uniquePayloadBytes;
  final int referencedBytes;
  final int unreferencedPayloadCount;
  final int unreferencedPayloadBytes;
  final List<GlobeSharedTilePayloadIntegrityEntry> entries;
  final String digestAlgorithm;

  List<GlobeSharedTilePayloadIntegrityEntry> get inconsistentEntries =>
      List.unmodifiable(entries.where(
        (entry) => !entry.consistentAcrossOwners || entry.missingPayload,
      ));
}

/// Audits payload integrity and storage usage, and delegates safe collection
/// to a backend with an atomic zero-reference maintenance capability.
class GlobeSharedTilePayloadMaintenance {
  GlobeSharedTilePayloadMaintenance({
    required this.store,
    required this.digest,
  }) {
    if (digest.algorithm.trim().isEmpty) {
      throw ArgumentError.value(digest.algorithm, 'digest.algorithm');
    }
  }

  final GlobeSharedTilePayloadMaintenanceStore store;
  final GlobeSharedTilePayloadDigest digest;

  /// Scans the complete payload namespace. The result is diagnostic and is
  /// not a transactionally consistent snapshot unless the adapter guarantees
  /// snapshot isolation for enumeration and reads.
  Future<GlobeSharedTilePayloadAuditReport> audit() async {
    final physicalKeys = (await store.listAllPayloadKeys()).toSet();
    final owners = await store.listAllOwners();
    final referencedByKey = <String, Set<String>>{};
    for (final owner in owners) {
      for (final key in await store.listPayloadKeys(owner)) {
        referencedByKey.putIfAbsent(key, () => <String>{}).add(owner);
      }
    }
    final keys = <String>{
      ...physicalKeys,
      ...referencedByKey.keys,
    }.toList()
      ..sort();
    var references = 0;
    var referencedBytes = 0;
    var uniqueBytes = 0;
    var unreferencedCount = 0;
    var unreferencedBytes = 0;
    final entries = <GlobeSharedTilePayloadIntegrityEntry>[];

    for (final key in keys) {
      final keyOwners = (await store.listOwnersForPayload(key)).toSet()
        ..addAll(referencedByKey[key] ?? const <String>{});
      final sortedOwners = keyOwners.toList()..sort();
      final bytes = await store.readPayload(key);
      if (bytes == null) {
        for (final owner in sortedOwners) {
          final reference = await store.readReference(owner, key);
          if (reference != null) {
            references++;
            referencedBytes += reference.bytes.length;
          }
        }
        entries.add(GlobeSharedTilePayloadIntegrityEntry(
          payloadKey: key,
          ownerCount: sortedOwners.length,
          byteLength: 0,
          digest: '',
          consistentAcrossOwners: false,
          missingPayload: true,
        ));
        continue;
      }

      final fingerprint = digest.digest(bytes);
      uniqueBytes += bytes.length;
      if (sortedOwners.isEmpty) {
        unreferencedCount++;
        unreferencedBytes += bytes.length;
      }

      var consistent = true;
      for (final owner in sortedOwners) {
        final reference = await store.readReference(owner, key);
        if (reference == null) {
          consistent = false;
          continue;
        }
        references++;
        referencedBytes += reference.bytes.length;
        if (reference.bytes.length != bytes.length ||
            digest.digest(reference.bytes) != fingerprint) {
          consistent = false;
        }
      }

      entries.add(GlobeSharedTilePayloadIntegrityEntry(
        payloadKey: key,
        ownerCount: sortedOwners.length,
        byteLength: bytes.length,
        digest: '$fingerprint',
        consistentAcrossOwners: consistent,
        missingPayload: false,
      ));
    }

    return GlobeSharedTilePayloadAuditReport(
      payloadCount: keys.length,
      ownerReferenceCount: references,
      uniquePayloadBytes: uniqueBytes,
      referencedBytes: referencedBytes,
      unreferencedPayloadCount: unreferencedCount,
      unreferencedPayloadBytes: unreferencedBytes,
      entries: List.unmodifiable(entries),
      digestAlgorithm: digest.algorithm,
    );
  }

  /// Collects only payloads that the backend confirms have zero references.
  ///
  /// The backend rechecks ownership atomically at deletion time. This is
  /// intentionally separate from [audit], since a diagnostic snapshot can
  /// become stale before a cleanup is applied.
  Future<GlobeSharedTilePayloadGarbageCollectionResult> collect({
    bool dryRun = true,
    int? maxPayloads,
  }) {
    if (maxPayloads != null && maxPayloads <= 0) {
      throw ArgumentError.value(maxPayloads, 'maxPayloads', 'Must be positive.');
    }
    return store.collectUnreferencedPayloads(
      dryRun: dryRun,
      maxPayloads: maxPayloads,
    );
  }
}
