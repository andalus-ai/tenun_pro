import 'dart:typed_data';

import 'globe_tiles.dart';

/// A rectangular WGS84 region to make available as an offline tile pack.
///
/// Longitudes are in [-180, 180]. Set [west] greater than [east] to describe
/// a region crossing the antimeridian (for example, 170 to -170).
class GlobeTileRegion {
  const GlobeTileRegion({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;

  void validate() {
    if (!west.isFinite ||
        !east.isFinite ||
        !south.isFinite ||
        !north.isFinite ||
        west < -180 ||
        west > 180 ||
        east < -180 ||
        east > 180 ||
        south < -90 ||
        north > 90 ||
        south > north) {
      throw ArgumentError('Region must contain finite WGS84 bounds.');
    }
  }
}

/// A deterministic, bounded list of canonical XYZ tiles for a region.
class GlobeOfflineTilePackPlan {
  GlobeOfflineTilePackPlan({
    required this.source,
    required this.region,
    required this.minZoom,
    required this.maxZoom,
    required Iterable<GlobeTileCoordinate> tiles,
    this.estimatedBytes,
  }) : tiles = List.unmodifiable(tiles);

  final GlobeTileSourceMetadata source;
  final GlobeTileRegion region;
  final int minZoom;
  final int maxZoom;
  final List<GlobeTileCoordinate> tiles;

  /// Null when the caller did not provide a per-tile size estimate.
  final int? estimatedBytes;

  int get tileCount => tiles.length;

  GlobeOfflineTilePackManifest createManifest({
    required String packId,
    required DateTime createdAt,
  }) {
    return GlobeOfflineTilePackManifest(
      packId: packId,
      sourceId: source.id,
      sourceName: source.name,
      attribution: source.attribution,
      license: source.license,
      scheme: source.scheme,
      region: region,
      minZoom: minZoom,
      maxZoom: maxZoom,
      tiles: tiles,
      estimatedBytes: estimatedBytes,
      createdAt: createdAt,
    );
  }
}

/// Builds explicit offline-pack plans without performing network or storage IO.
abstract final class GlobeOfflineTilePackPlanner {
  /// Enumerates tiles intersecting [region] at every zoom in [minZoom]..[maxZoom].
  ///
  /// [maxTiles] is a hard safety limit. Planning throws before returning a
  /// partial plan when the region would exceed that limit. The plan stores
  /// canonical XYZ coordinates even when the provider uses TMS addressing.
  static GlobeOfflineTilePackPlan plan({
    required GlobeTileSourceMetadata source,
    required GlobeTileRegion region,
    required int minZoom,
    required int maxZoom,
    int maxTiles = 10000,
    int? estimatedBytesPerTile,
  }) {
    source.validate();
    region.validate();
    if (minZoom < source.minZoom ||
        maxZoom > source.maxZoom ||
        minZoom > maxZoom) {
      throw ArgumentError(
        'Pack zoom range must be inside source range '
        '${source.minZoom}..${source.maxZoom}.',
      );
    }
    if (maxTiles <= 0) {
      throw ArgumentError.value(maxTiles, 'maxTiles', 'Must be positive.');
    }
    if (estimatedBytesPerTile != null && estimatedBytesPerTile < 0) {
      throw ArgumentError.value(
        estimatedBytesPerTile,
        'estimatedBytesPerTile',
        'Cannot be negative.',
      );
    }

    final tiles = <GlobeTileCoordinate>[];
    final seen = <GlobeTileCoordinate>{};
    for (var zoom = minZoom; zoom <= maxZoom; zoom++) {
      final northWest = GlobeTileMath.fromGeographic(
        latitude: region.north,
        longitude: region.west,
        zoom: zoom,
      );
      final southEast = GlobeTileMath.fromGeographic(
        latitude: region.south,
        longitude: region.east,
        zoom: zoom,
      );
      final size = GlobeTileMath.matrixSizeAtZoom;
      final yStart = northWest.y;
      final yEnd = southEast.y;
      final xRanges = region.west <= region.east
          ? <(int, int)>[(northWest.x, southEast.x)]
          : <(int, int)>[(northWest.x, size - 1), (0, southEast.x)];

      for (var y = yStart; y <= yEnd; y++) {
        for (final range in xRanges) {
          for (var x = range.$1; x <= range.$2; x++) {
            final tile = GlobeTileCoordinate(zoom: zoom, x: x, y: y);
            if (!seen.add(tile)) continue;
            if (tiles.length == maxTiles) {
              throw StateError(
                'Offline tile plan exceeds maxTiles ($maxTiles). '
                'Narrow the region or zoom range.',
              );
            }
            tiles.add(tile);
          }
        }
      }
    }

    tiles.sort((a, b) {
      final zoomOrder = a.zoom.compareTo(b.zoom);
      if (zoomOrder != 0) return zoomOrder;
      final yOrder = a.y.compareTo(b.y);
      return yOrder != 0 ? yOrder : a.x.compareTo(b.x);
    });
    final estimatedBytes = estimatedBytesPerTile == null
        ? null
        : tiles.length * estimatedBytesPerTile;
    return GlobeOfflineTilePackPlan(
      source: source,
      region: region,
      minZoom: minZoom,
      maxZoom: maxZoom,
      tiles: tiles,
      estimatedBytes: estimatedBytes,
    );
  }
}

/// Serializable metadata contract for an offline tile pack.
///
/// Implementations of [GlobeOfflineTilePackStore] decide how this manifest and
/// its tile bytes are persisted. Credentials and provider request URLs are
/// deliberately excluded.
class GlobeOfflineTilePackManifest {
  GlobeOfflineTilePackManifest({
    required this.packId,
    required this.sourceId,
    required this.sourceName,
    required this.attribution,
    required this.region,
    required this.minZoom,
    required this.maxZoom,
    required Iterable<GlobeTileCoordinate> tiles,
    required this.createdAt,
    this.license,
    this.scheme = GlobeTileScheme.xyz,
    this.estimatedBytes,
    Iterable<GlobeOfflineTilePackTileIntegrity> integrity = const [],
  }) : tiles = List.unmodifiable(tiles),
       integrity = List.unmodifiable(integrity) {
    if (packId.trim().isEmpty ||
        sourceId.trim().isEmpty ||
        sourceName.trim().isEmpty ||
        attribution.trim().isEmpty) {
      throw ArgumentError('Pack and source identity/attribution are required.');
    }
    region.validate();
    if (minZoom < 0 || maxZoom < minZoom || maxZoom > 30) {
      throw ArgumentError('Manifest zoom range must be within 0..30.');
    }
    if (estimatedBytes != null && estimatedBytes! < 0) {
      throw ArgumentError.value(estimatedBytes, 'estimatedBytes');
    }
    final tileSet = this.tiles.toSet();
    if (tileSet.length != this.tiles.length) {
      throw ArgumentError('Manifest tiles must be unique.');
    }
    final integrityTiles = <GlobeTileCoordinate>{};
    for (final item in this.integrity) {
      if (item.algorithm.trim().isEmpty ||
          item.digest.trim().isEmpty ||
          !tileSet.contains(item.tile) ||
          !integrityTiles.add(item.tile)) {
        throw ArgumentError(
          'Integrity entries must reference unique manifest tiles.',
        );
      }
    }
    for (final tile in this.tiles) {
      if (tile.zoom < minZoom || tile.zoom > maxZoom) {
        throw ArgumentError('Manifest tile is outside its zoom range.');
      }
      GlobeTileMath.bounds(tile);
    }
  }

  final String packId;
  final String sourceId;
  final String sourceName;
  final String attribution;
  final String? license;
  final GlobeTileScheme scheme;
  final GlobeTileRegion region;
  final int minZoom;
  final int maxZoom;
  final List<GlobeTileCoordinate> tiles;
  final int? estimatedBytes;
  final DateTime createdAt;
  final List<GlobeOfflineTilePackTileIntegrity> integrity;

  GlobeOfflineTilePackTileIntegrity? integrityFor(GlobeTileCoordinate tile) {
    for (final item in integrity) {
      if (item.tile == tile) return item;
    }
    return null;
  }

  int get tileCount => tiles.length;
}

/// Expected encoded-payload digest for one canonical tile coordinate.
class GlobeOfflineTilePackTileIntegrity {
  const GlobeOfflineTilePackTileIntegrity({
    required this.tile,
    required this.algorithm,
    required this.digest,
  });
  final GlobeTileCoordinate tile;
  final String algorithm;
  final String digest;
}

/// Computes a stable digest for encoded tile bytes.
abstract interface class GlobeOfflineTilePackDigest {
  String get algorithm;
  String digest(Uint8List bytes);
}

/// Persistence SPI for offline packs.
///
/// Store tile payloads under canonical XYZ coordinates. A provider adapter
/// converts y to TMS only when making requests. Implementations should commit
/// tile bytes before marking a tile complete in their manifest, and should
/// make pack deletion remove both metadata and tile payloads.
abstract interface class GlobeOfflineTilePackStore {
  Future<void> saveManifest(GlobeOfflineTilePackManifest manifest);

  Future<GlobeOfflineTilePackManifest?> readManifest(String packId);

  Future<void> writeTile(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  );

  Future<Uint8List?> readTile(String packId, GlobeTileCoordinate coordinate);

  Future<void> deletePack(String packId);
}

/// Optional capability for pack-level atomic metadata and ownership changes.
///
/// Implementations commit manifest replacement and stale tile-reference cleanup
/// as one durable operation, and commit manifest deletion plus owner-reference
/// release as one durable operation. Tile payload writes remain individually
/// atomic through [GlobeOfflineTilePackAtomicWriter]. This contract prevents a
/// crash from leaving a deleted pack manifest with its old owner references,
/// or a replacement manifest with references to tiles outside its new plan.
abstract interface class GlobeTransactionalOfflineTilePackStore
    implements GlobeOfflineTilePackStore {
  /// Atomically replaces [manifest] and removes references not valid for it.
  ///
  /// Existing references are retained only when both source identity and
  /// canonical tile coordinate remain in the replacement manifest.
  Future<void> replaceManifestAtomically(
    GlobeOfflineTilePackManifest manifest,
  );

  /// Atomically removes the manifest and all references owned by [packId].
  Future<void> deletePackAtomically(String packId);
}

/// Optional catalog capability for stores that can enumerate saved packs.
///
/// Kept separate from [GlobeOfflineTilePackStore] so existing store adapters
/// remain source-compatible. Returned manifests should be stable snapshots.
abstract interface class GlobeOfflineTilePackCatalog
    implements GlobeOfflineTilePackStore {
  Future<List<GlobeOfflineTilePackManifest>> listManifests();
}

/// Optional store capability for atomic replacement of one tile payload.
///
/// Implementations must make the new payload visible wholly or not at all;
/// readers must never observe a partially written tile. This is a per-tile
/// guarantee, not an all-or-nothing transaction across an entire pack.
abstract interface class GlobeOfflineTilePackAtomicWriter
    implements GlobeOfflineTilePackStore {
  Future<void> writeTileAtomically(
    String packId,
    GlobeTileCoordinate coordinate,
    Uint8List bytes,
  );
}

/// Optional store capability for serializing operations on one pack.
///
/// The callback must not begin until the pack lock is acquired, and the lock
/// must be released on both success and failure. Persistent adapters may
/// implement this with a database transaction, OS file lock, or lease to
/// coordinate separate manager instances and processes. An in-memory mutex
/// only coordinates callers sharing that adapter instance.
abstract interface class GlobeOfflineTilePackOperationCoordinator
    implements GlobeOfflineTilePackStore {
  Future<T> runExclusive<T>(String packId, Future<T> Function() operation);
}

/// Durable state of an offline-pack acquisition operation.
enum GlobeOfflineTilePackJournalStatus {
  inProgress,
  completed,
  incomplete,
  cancelled,
}

/// Crash-recovery checkpoint for one pack acquisition.
///
/// The journal is a recovery hint, not proof that a tile exists. On resume,
/// the manager reconciles every coordinate against the store and verifies
/// payload digests before deciding what can be reused.
class GlobeOfflineTilePackJournal {
  GlobeOfflineTilePackJournal({
    required this.manifest,
    required this.status,
    required Iterable<GlobeTileCoordinate> committedTiles,
    required this.updatedAt,
  }) : committedTiles = List.unmodifiable(committedTiles) {
    final allowed = manifest.tiles.toSet();
    if (this.committedTiles.toSet().length != this.committedTiles.length ||
        this.committedTiles.any((tile) => !allowed.contains(tile))) {
      throw ArgumentError(
        'Journal checkpoints must contain unique coordinates from the manifest.',
      );
    }
  }

  final GlobeOfflineTilePackManifest manifest;
  final GlobeOfflineTilePackJournalStatus status;
  final List<GlobeTileCoordinate> committedTiles;
  final DateTime updatedAt;

  /// Whether this checkpoint describes the same planned tile set and source.
  ///
  /// A changed plan starts a fresh journal; persisted tile bytes are still
  /// independently checked by the manager before reuse.
  bool matches(GlobeOfflineTilePackManifest candidate) {
    if (manifest.packId != candidate.packId ||
        manifest.sourceId != candidate.sourceId ||
        manifest.scheme != candidate.scheme ||
        manifest.minZoom != candidate.minZoom ||
        manifest.maxZoom != candidate.maxZoom ||
        manifest.tiles.length != candidate.tiles.length ||
        manifest.integrity.length != candidate.integrity.length) {
      return false;
    }
    final tiles = manifest.tiles.toSet();
    if (candidate.tiles.any((tile) => !tiles.contains(tile))) return false;
    for (final item in manifest.integrity) {
      final other = candidate.integrityFor(item.tile);
      if (other == null ||
          other.algorithm != item.algorithm ||
          other.digest != item.digest) {
        return false;
      }
    }
    return true;
  }
}

/// Optional durable journal capability for crash recovery.
///
/// Implementations must durably replace a journal record before completing
/// each method. The journal may lag a tile write if the process crashes
/// between the two commits; recovery always reconciles against actual payloads.
abstract interface class GlobeOfflineTilePackJournalStore
    implements GlobeOfflineTilePackStore {
  Future<GlobeOfflineTilePackJournal?> readJournal(String packId);

  Future<void> writeJournal(GlobeOfflineTilePackJournal journal);
}

/// Optional capability for reconciling payloads left behind by an older plan.
///
/// Implementations remove every stored tile for [packId] whose canonical XYZ
/// coordinate is not in [retainedTiles], and return the number removed. The
/// operation must be serialized with pack acquisition/deletion by the
/// [GlobeOfflineTilePackOperationCoordinator] when concurrent access is
/// possible. Stores that cannot enumerate their tile keys can omit this
/// capability; their existing behavior remains unchanged.
abstract interface class GlobeOfflineTilePackTileReconciler
    implements GlobeOfflineTilePackStore {
  Future<int> removeUnreferencedTiles(
    String packId,
    Set<GlobeTileCoordinate> retainedTiles,
  );
}

/// Optional retention metadata for offline-pack quota management.
class GlobeOfflineTilePackRetention {
  const GlobeOfflineTilePackRetention({
    this.isPinned = false,
    this.lastAccessedAt,
  });

  /// Pinned packs are never selected for automatic eviction.
  final bool isPinned;

  /// Most recent application-reported use; null falls back to manifest creation.
  final DateTime? lastAccessedAt;
}

/// Optional persistence capability for pinning and LRU metadata.
abstract interface class GlobeOfflineTilePackRetentionStore
    implements GlobeOfflineTilePackStore {
  Future<GlobeOfflineTilePackRetention?> readRetention(String packId);

  Future<void> writeRetention(
    String packId,
    GlobeOfflineTilePackRetention retention,
  );
}

/// Optional application-owned registry for packs currently in use.
///
/// Implementations should include readers/renderers that hold active tile
/// leases, not only downloads. Use the operation coordinator as well to
/// serialize deletion against acquisition and inspection.
abstract interface class GlobeOfflineTilePackUseRegistry
    implements GlobeOfflineTilePackStore {
  Future<bool> isPackInUse(String packId);
}
