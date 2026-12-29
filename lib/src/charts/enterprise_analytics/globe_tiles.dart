import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

/// Addressing convention used by a raster tile source.
enum GlobeTileScheme {
  /// XYZ / Slippy Map convention: y increases from north to south.
  xyz,

  /// TMS convention: y increases from south to north.
  tms,
}

/// Canonical tile coordinate. The stored [y] is always XYZ-oriented;
/// [sourceY] converts it for a source using the TMS scheme.
class GlobeTileCoordinate {
  const GlobeTileCoordinate({required this.zoom, required this.x, required this.y});

  final int zoom;
  final int x;
  final int y;

  int get sourceYForXyz => y;

  int sourceY(GlobeTileScheme scheme) =>
      scheme == GlobeTileScheme.xyz ? y : (1 << zoom) - 1 - y;

  String cacheKey(String sourceId) => '$sourceId/$zoom/$x/$y';

  @override
  bool operator ==(Object other) =>
      other is GlobeTileCoordinate &&
      other.zoom == zoom &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(zoom, x, y);

  @override
  String toString() => 'GlobeTileCoordinate(z: $zoom, x: $x, y: $y)';
}

/// Geographic extent of a Web Mercator tile in degrees.
class GlobeTileBounds {
  const GlobeTileBounds({
    required this.west,
    required this.south,
    required this.east,
    required this.north,
  });

  final double west;
  final double south;
  final double east;
  final double north;
}

/// Web Mercator tile math. Coordinates returned by this class use XYZ y
/// orientation regardless of the eventual source's tile scheme.
abstract final class GlobeTileMath {
  static const double maxLatitude = 85.0511287798066;

  static int get matrixSizeAtZoom(int zoom) {
    _validateZoom(zoom);
    return 1 << zoom;
  }

  static GlobeTileCoordinate fromGeographic({
    required double latitude,
    required double longitude,
    required int zoom,
  }) {
    _validateZoom(zoom);
    if (!latitude.isFinite || !longitude.isFinite ||
        latitude < -90 || latitude > 90 ||
        longitude < -180 || longitude > 180) {
      throw ArgumentError('Latitude/longitude must be finite WGS84 degrees.');
    }

    final size = 1 << zoom;
    final clampedLatitude = latitude.clamp(-maxLatitude, maxLatitude);
    final normalizedLongitude = longitude == 180 ? 180 - 1e-10 : longitude;
    final x = (((normalizedLongitude + 180) / 360) * size)
        .floor()
        .clamp(0, size - 1)
        .toInt();
    final latitudeRadians = clampedLatitude * math.pi / 180;
    final mercator = math.log(
      math.tan(latitudeRadians) + 1 / math.cos(latitudeRadians),
    );
    final y = ((1 - mercator / math.pi) / 2 * size)
        .floor()
        .clamp(0, size - 1)
        .toInt();
    return GlobeTileCoordinate(zoom: zoom, x: x, y: y);
  }

  static GlobeTileBounds bounds(GlobeTileCoordinate tile) {
    _validateTile(tile);
    final size = 1 << tile.zoom;
    final west = tile.x / size * 360 - 180;
    final east = (tile.x + 1) / size * 360 - 180;
    final north = _latitudeAtTileY(tile.y, size);
    final south = _latitudeAtTileY(tile.y + 1, size);
    return GlobeTileBounds(
      west: west,
      south: south,
      east: east,
      north: north,
    );
  }

  static double _latitudeAtTileY(int y, int size) {
    final n = math.pi * (1 - 2 * y / size);
    return math.atan(math.sin(n)) * 180 / math.pi;
  }

  static void _validateZoom(int zoom) {
    if (zoom < 0 || zoom > 30) {
      throw RangeError.range(zoom, 0, 30, 'zoom');
    }
  }

  static void _validateTile(GlobeTileCoordinate tile) {
    _validateZoom(tile.zoom);
    final size = 1 << tile.zoom;
    if (tile.x < 0 || tile.x >= size || tile.y < 0 || tile.y >= size) {
      throw RangeError('Tile x/y must be inside the zoom matrix.');
    }
  }
}

/// Attribution and capability metadata supplied by each raster source.
class GlobeTileSourceMetadata {
  const GlobeTileSourceMetadata({
    required this.id,
    required this.name,
    required this.attribution,
    this.license,
    this.minZoom = 0,
    this.maxZoom = 18,
    this.tileSize = 256,
    this.scheme = GlobeTileScheme.xyz,
  });

  final String id;
  final String name;
  final String attribution;
  final String? license;
  final int minZoom;
  final int maxZoom;
  final int tileSize;
  final GlobeTileScheme scheme;

  void validate() {
    if (id.trim().isEmpty || name.trim().isEmpty || attribution.trim().isEmpty) {
      throw ArgumentError('Tile source id, name, and attribution are required.');
    }
    if (minZoom < 0 || maxZoom < minZoom || maxZoom > 30) {
      throw ArgumentError('Tile source zoom range must be within 0..30.');
    }
    if (tileSize <= 0) {
      throw ArgumentError.value(tileSize, 'tileSize', 'Must be positive.');
    }
  }
}

/// A request passed to a tile source. [coordinate] remains canonical XYZ;
/// [sourceY] is the y index expected by the source's configured scheme.
class GlobeTileRequest {
  const GlobeTileRequest({
    required this.coordinate,
    required this.sourceY,
  });

  final GlobeTileCoordinate coordinate;
  final int sourceY;
}

/// Pluggable raster tile source. Implementations own networking, credentials,
/// decoding policy, retry behavior, and provider-specific terms of use.
abstract interface class GlobeRasterTileSource {
  GlobeTileSourceMetadata get metadata;
  Future<Uint8List?> loadTile(GlobeTileRequest request);
}

/// Provider identity and legal metadata for bytes returned by one source.
class GlobeTileProvenance {
  const GlobeTileProvenance({
    required this.sourceId,
    required this.sourceName,
    required this.attribution,
    this.license,
  });
  factory GlobeTileProvenance.fromMetadata(GlobeTileSourceMetadata metadata) =>
      GlobeTileProvenance(
        sourceId: metadata.id,
        sourceName: metadata.name,
        attribution: metadata.attribution,
        license: metadata.license,
      );
  final String sourceId;
  final String sourceName;
  final String attribution;
  final String? license;
}

/// Encoded tile bytes plus the provider that actually supplied them.
class GlobeTileLoadResult {
  GlobeTileLoadResult({required Uint8List bytes, this.provenance})
      : bytes = Uint8List.fromList(bytes);
  final Uint8List bytes;
  final GlobeTileProvenance? provenance;
  GlobeTileLoadResult copy() =>
      GlobeTileLoadResult(bytes: bytes, provenance: provenance);
}

/// Optional richer source contract that reports actual provider provenance.
abstract interface class GlobeProvenanceRasterTileSource
    implements GlobeRasterTileSource {
  Future<GlobeTileLoadResult?> loadTileWithProvenance(
    GlobeTileRequest request,
  );
}

/// Optional application-owned tile cache.
abstract interface class GlobeTileCache {
  Future<Uint8List?> read(String key);
  Future<void> write(String key, Uint8List bytes);
}

/// Optional cache capability that persists provider provenance with bytes.
abstract interface class GlobeTileProvenanceCache implements GlobeTileCache {
  Future<GlobeTileLoadResult?> readTileEntry(String key);
  Future<void> writeTileEntry(String key, GlobeTileLoadResult result);
}

/// Bounded in-memory LRU implementation of [GlobeTileCache].
///
/// The cache stores encoded tile bytes (not decoded Flutter images) and
/// can be composed with [GlobeTileRepository]. Reads and writes use defensive
/// copies so callers cannot mutate cached contents after insertion or lookup.
/// Oversized entries are not retained. This cache is intentionally ephemeral;
/// applications needing persistence or offline packs should provide another
/// [GlobeTileCache] implementation.
class GlobeMemoryTileCache implements GlobeTileProvenanceCache {
  GlobeMemoryTileCache({
    this.maxEntries = 512,
    this.maxBytes = 64 * 1024 * 1024,
  }) {
    if (maxEntries <= 0 || maxBytes <= 0) {
      throw ArgumentError('Memory tile cache limits must be positive.');
    }
  }

  final int maxEntries;
  final int maxBytes;
  final LinkedHashMap<String, GlobeTileLoadResult> _entries = LinkedHashMap();
  int _residentBytes = 0;

  int get length => _entries.length;
  int get residentBytes => _residentBytes;

  @override
  Future<Uint8List?> read(String key) async {
    final entry = _entries.remove(key);
    if (entry == null) return null;
    _entries[key] = entry;
    return Uint8List.fromList(entry.bytes);
  }

  @override
  Future<void> write(String key, Uint8List bytes) async {
    await writeTileEntry(key, GlobeTileLoadResult(bytes: bytes));
  }

  @override
  Future<GlobeTileLoadResult?> readTileEntry(String key) async {
    final entry = _entries.remove(key);
    if (entry == null) return null;
    _entries[key] = entry;
    return entry.copy();
  }

  @override
  Future<void> writeTileEntry(String key, GlobeTileLoadResult result) async {
    final previous = _entries.remove(key);
    if (previous != null) _residentBytes -= previous.bytes.lengthInBytes;
    if (result.bytes.lengthInBytes > maxBytes) return;
    final copy = result.copy();
    _entries[key] = copy;
    _residentBytes += copy.bytes.lengthInBytes;
    while (_entries.length > maxEntries || _residentBytes > maxBytes) {
      final oldestKey = _entries.keys.first;
      final oldest = _entries.remove(oldestKey)!;
      _residentBytes -= oldest.bytes.lengthInBytes;
    }
  }

  /// Removes one cache entry and reports whether it existed.
  Future<bool> remove(String key) async {
    final removed = _entries.remove(key);
    if (removed == null) return false;
    _residentBytes -= removed.bytes.lengthInBytes;
    return true;
  }

  /// Removes entries whose keys begin with [prefix], preserving other
  /// namespaces in a shared hot cache.
  Future<int> removeNamespace(String prefix) async {
    final keys = _entries.keys
        .where((key) => key.startsWith(prefix))
        .toList(growable: false);
    for (final key in keys) {
      final removed = _entries.remove(key)!;
      _residentBytes -= removed.bytes.lengthInBytes;
    }
    return keys.length;
  }

  /// Clears all encoded tile bytes.
  Future<void> clear() async {
    _entries.clear();
    _residentBytes = 0;
  }
}

/// Fetches tiles through a source and optional cache, coalescing concurrent
/// requests for the same source/tile pair. Use [getTileWithProvenance] when
/// callers need the actual provider attribution and license.
class GlobeTileRepository {
  GlobeTileRepository({required this.source, this.cache}) {
    source.metadata.validate();
  }

  final GlobeRasterTileSource source;
  final GlobeTileCache? cache;
  final Map<String, Future<GlobeTileLoadResult?>> _inFlight = {};

  Future<Uint8List?> getTile(GlobeTileCoordinate coordinate) async =>
      (await getTileWithProvenance(coordinate))?.bytes;

  Future<GlobeTileLoadResult?> getTileWithProvenance(
    GlobeTileCoordinate coordinate,
  ) async {
    final metadata = source.metadata;
    if (coordinate.zoom < metadata.minZoom ||
        coordinate.zoom > metadata.maxZoom) {
      throw RangeError(
        'Zoom ${coordinate.zoom} is outside source range '
        '${metadata.minZoom}..${metadata.maxZoom}.',
      );
    }
    GlobeTileMath.bounds(coordinate);
    final key = coordinate.cacheKey(metadata.id);

    if (cache is GlobeTileProvenanceCache) {
      final cached =
          await (cache! as GlobeTileProvenanceCache).readTileEntry(key);
      if (cached != null) return cached;
    } else {
      final cached = await cache?.read(key);
      if (cached != null) {
        return GlobeTileLoadResult(
          bytes: cached,
          provenance: source is GlobeProvenanceRasterTileSource
              ? null
              : GlobeTileProvenance.fromMetadata(metadata),
        );
      }
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;
    final request = GlobeTileRequest(
      coordinate: coordinate,
      sourceY: coordinate.sourceY(metadata.scheme),
    );
    final future = _loadAndCache(key, request);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<GlobeTileLoadResult?> _loadAndCache(
    String key,
    GlobeTileRequest request,
  ) async {
    final GlobeTileLoadResult? result;
    if (source is GlobeProvenanceRasterTileSource) {
      result = await (source as GlobeProvenanceRasterTileSource)
          .loadTileWithProvenance(request);
    } else {
      final bytes = await source.loadTile(request);
      result = bytes == null
          ? null
          : GlobeTileLoadResult(
              bytes: bytes,
              provenance: GlobeTileProvenance.fromMetadata(source.metadata),
            );
    }
    if (result != null && cache != null) {
      if (cache is GlobeTileProvenanceCache) {
        await (cache! as GlobeTileProvenanceCache).writeTileEntry(key, result);
      } else {
        await cache!.write(key, result.bytes);
      }
    }
    return result?.copy();
  }
}
