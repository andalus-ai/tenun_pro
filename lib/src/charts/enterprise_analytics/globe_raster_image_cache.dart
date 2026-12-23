import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'globe_tiles.dart';

/// Decodes encoded raster bytes into a Flutter image.
///
/// The interface is injectable so applications and tests can provide a
/// decoder with their own isolate, codec, or image-format policy.
abstract interface class GlobeRasterImageDecoder {
  Future<ui.Image?> decode(Uint8List bytes);
}

/// Default Flutter codec-backed raster image decoder.
class FlutterGlobeRasterImageDecoder implements GlobeRasterImageDecoder {
  const FlutterGlobeRasterImageDecoder();

  @override
  Future<ui.Image?> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }
}

/// A decoded tile image held by [GlobeRasterImageCache].
///
/// Always call [release] when the renderer no longer needs the image. The
/// cache will not dispose a leased image; eviction may temporarily exceed the
/// configured budget while all candidate images are in use.
class GlobeRasterTileLease {
  GlobeRasterTileLease._({
    required this.requestedTile,
    required this.resolvedTile,
    required this.image,
    required this.sourceRect,
    required this._release,
  });

  final GlobeTileCoordinate requestedTile;
  final GlobeTileCoordinate resolvedTile;
  final ui.Image image;

  /// Pixel rectangle to sample from [image]. This is a subregion when a
  /// lower-zoom ancestor is used as a progressive fallback.
  final ui.Rect sourceRect;

  final void Function() _release;
  bool _released = false;

  int get zoomDelta => requestedTile.zoom - resolvedTile.zoom;

  void release() {
    if (_released) return;
    _released = true;
    _release();
  }
}

class _DecodedTileEntry {
  _DecodedTileEntry(this.image) : byteSize = image.width * image.height * 4;

  final ui.Image image;
  final int byteSize;
  int leases = 0;
  bool evicted = false;
}

/// Bounded decoded-image cache with request coalescing and ancestor fallback.
///
/// The cache owns decoded [ui.Image] instances. It is deliberately separate
/// from [GlobeTileRepository], which owns encoded bytes and provider access.
/// Images are evicted using least-recently-used order, but leased images remain
/// alive until their final lease is released.
class GlobeRasterImageCache {
  GlobeRasterImageCache({
    required this.repository,
    GlobeRasterImageDecoder decoder = const FlutterGlobeRasterImageDecoder(),
    this.maxEntries = 128,
    this.maxBytes = 64 * 1024 * 1024,
  })  : decoder = decoder,
        _metadata = repository.source.metadata {
    _metadata.validate();
    if (maxEntries <= 0 || maxBytes <= 0) {
      throw ArgumentError('Image cache limits must be positive.');
    }
  }

  final GlobeTileRepository repository;
  final GlobeRasterImageDecoder decoder;
  final GlobeTileSourceMetadata _metadata;
  final int maxEntries;
  final int maxBytes;

  // LinkedHashMap iteration order is the LRU order, oldest first.
  final LinkedHashMap<String, _DecodedTileEntry> _entries = LinkedHashMap();
  final Map<String, Future<_DecodedTileEntry?>> _inFlight = {};
  int _residentBytes = 0;
  bool _disposed = false;

  int get length => _entries.length;
  int get residentBytes => _residentBytes;
  bool get isDisposed => _disposed;

  /// Acquires [coordinate], falling back through parent tiles down to
  /// [minimumFallbackZoom] when the requested tile is unavailable.
  ///
  /// The returned lease's [GlobeRasterTileLease.sourceRect] identifies the
  /// correct child quadrant within an ancestor tile. The caller owns the lease
  /// and must release it after painting.
  Future<GlobeRasterTileLease?> acquire(
    GlobeTileCoordinate coordinate, {
    int? minimumFallbackZoom,
  }) async {
    _ensureOpen();
    GlobeTileMath.bounds(coordinate);
    if (coordinate.zoom < _metadata.minZoom ||
        coordinate.zoom > _metadata.maxZoom) {
      throw RangeError('Requested tile zoom is outside source limits.');
    }
    final minimumZoom = (minimumFallbackZoom ?? _metadata.minZoom)
        .clamp(_metadata.minZoom, coordinate.zoom)
        .toInt();

    for (var zoom = coordinate.zoom; zoom >= minimumZoom; zoom--) {
      final delta = coordinate.zoom - zoom;
      final scale = 1 << delta;
      final candidate = GlobeTileCoordinate(
        zoom: zoom,
        x: coordinate.x >> delta,
        y: coordinate.y >> delta,
      );
      final entry = await _load(candidate);
      if (entry == null) continue;
      _ensureOpen();
      entry.leases++;
      _touch(candidate.cacheKey(_metadata.id));
      _evictIfNeeded();
      final width = entry.image.width.toDouble();
      final height = entry.image.height.toDouble();
      final left = (coordinate.x % scale) / scale * width;
      final top = (coordinate.y % scale) / scale * height;
      final sourceRect = ui.Rect.fromLTWH(
        left,
        top,
        width / scale,
        height / scale,
      );
      return GlobeRasterTileLease._(
        requestedTile: coordinate,
        resolvedTile: candidate,
        image: entry.image,
        sourceRect: sourceRect,
        _release: () => _release(candidate.cacheKey(_metadata.id), entry),
      );
    }
    return null;
  }

  Future<_DecodedTileEntry?> _load(GlobeTileCoordinate coordinate) async {
    _ensureOpen();
    final key = coordinate.cacheKey(_metadata.id);
    final cached = _entries.remove(key);
    if (cached != null) {
      _entries[key] = cached;
      return cached;
    }
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = _decodeTile(coordinate);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<_DecodedTileEntry?> _decodeTile(
    GlobeTileCoordinate coordinate,
  ) async {
    final bytes = await repository.getTile(coordinate);
    if (bytes == null || _disposed) return null;
    final image = await decoder.decode(bytes);
    if (image == null) return null;
    if (_disposed) {
      image.dispose();
      return null;
    }
    final entry = _DecodedTileEntry(image);
    final key = coordinate.cacheKey(_metadata.id);
    _entries[key] = entry;
    _residentBytes += entry.byteSize;
    // Keep this just-decoded entry alive until its awaiting acquire() call
    // obtains a lease, even when a single image exceeds the byte budget.
    _evictIfNeeded(protectedKey: key);
    return entry;
  }

  void _touch(String key) {
    final entry = _entries.remove(key);
    if (entry != null) _entries[key] = entry;
  }

  void _release(String key, _DecodedTileEntry entry) {
    if (entry.leases > 0) entry.leases--;
    if (entry.evicted && entry.leases == 0) {
      entry.image.dispose();
    }
    if (!_disposed) _evictIfNeeded();
  }

  void _evictIfNeeded({String? protectedKey}) {
    while (_entries.length > maxEntries || _residentBytes > maxBytes) {
      String? victimKey;
      _DecodedTileEntry? victim;
      for (final item in _entries.entries) {
        if (item.key != protectedKey && item.value.leases == 0) {
          victimKey = item.key;
          victim = item.value;
          break;
        }
      }
      if (victimKey == null || victim == null) break;
      _entries.remove(victimKey);
      _residentBytes -= victim.byteSize;
      victim.evicted = true;
      victim.image.dispose();
    }
  }

  /// Disposes unleased images immediately and leased images on final release.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _entries.values) {
      entry.evicted = true;
      if (entry.leases == 0) entry.image.dispose();
    }
    _entries.clear();
    _residentBytes = 0;
  }

  void _ensureOpen() {
    if (_disposed) {
      throw StateError('GlobeRasterImageCache has been disposed.');
    }
  }
}
