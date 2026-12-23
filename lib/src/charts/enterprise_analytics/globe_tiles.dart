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
    return math.atan(math.sinh(n)) * 180 / math.pi;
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

  /// Returns encoded image bytes, or null when the tile is not available.
  Future<Uint8List?> loadTile(GlobeTileRequest request);
}

/// Optional application-owned tile cache. Implementations can use memory,
/// disk, an offline pack, or a combination without imposing storage packages.
abstract interface class GlobeTileCache {
  Future<Uint8List?> read(String key);
  Future<void> write(String key, Uint8List bytes);
}

/// Bounded in-memory LRU implementation of [GlobeTileCache].
///
/// The cache stores encoded tile bytes (not decoded [ui.Image] objects) and
/// can be composed with [GlobeTileRepository]. Reads and writes use defensive
/// copies so callers cannot mutate cached contents after insertion or lookup.
/// Oversized entries are not retained. This cache is intentionally ephemeral;
/// applications needing persistence or offline packs should provide another
/// [GlobeTileCache] implementation.
class GlobeMemoryTileCache implements GlobeTileCache {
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
  final LinkedHashMap<String, Uint8List> _entries = LinkedHashMap();
  int _residentBytes = 0;

  int get length => _entries.length;
  int get residentBytes => _residentBytes;

  @override
  Future<Uint8List?> read(String key) async {
    final bytes = _entries.remove(key);
    if (bytes == null) return null;
    _entries[key] = bytes;
    return Uint8List.fromList(bytes);
  }

  @override
  Future<void> write(String key, Uint8List bytes) async {
    final previous = _entries.remove(key);
    if (previous != null) _residentBytes -= previous.lengthInBytes;
    if (bytes.lengthInBytes > maxBytes) return;

    final copy = Uint8List.fromList(bytes);
    _entries[key] = copy;
    _residentBytes += copy.lengthInBytes;
    while (_entries.length > maxEntries || _residentBytes > maxBytes) {
      final oldestKey = _entries.keys.first;
      final oldest = _entries.remove(oldestKey)!;
      _residentBytes -= oldest.lengthInBytes;
    }
  }

  /// Removes one cache entry and reports whether it existed.
  Future<bool> remove(String key) async {
    final removed = _entries.remove(key);
    if (removed == null) return false;
    _residentBytes -= removed.lengthInBytes;
    return true;
  }

  /// Clears all encoded tile bytes.
  Future<void> clear() async {
    _entries.clear();
    _residentBytes = 0;
  }
}

/// Fetches tiles through a source and optional cache, coalescing concurrent
/// requests for the same source/tile pair.
class GlobeTileRepository {
  GlobeTileRepository({
    required this.source,
    this.cache,
  }) {
    source.metadata.validate();
  }

  final GlobeRasterTileSource source;
  final GlobeTileCache? cache;
  final Map<String, Future<Uint8List?>> _inFlight = {};

  Future<Uint8List?> getTile(GlobeTileCoordinate coordinate) async {
    final metadata = source.metadata;
    if (coordinate.zoom < metadata.minZoom ||
        coordinate.zoom > metadata.maxZoom) {
      throw RangeError(
        'Zoom ${coordinate.zoom} is outside source range '
        '${metadata.minZoom}..${metadata.maxZoom}.',
      );
    }
    // Also validates x/y against the selected zoom matrix.
    GlobeTileMath.bounds(coordinate);
    final key = coordinate.cacheKey(metadata.id);
    final cached = await cache?.read(key);
    if (cached != null) return cached;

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

  Future<Uint8List?> _loadAndCache(
    String key,
    GlobeTileRequest request,
  ) async {
    final bytes = await source.loadTile(request);
    if (bytes != null && cache != null) {
      await cache!.write(key, bytes);
    }
    return bytes;
  }
}
