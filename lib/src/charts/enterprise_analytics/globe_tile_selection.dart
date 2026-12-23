import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'globe_chart.dart';
import 'globe_tiles.dart';

/// Result of camera-aware raster tile visibility selection.
class GlobeVisibleTileSet {
  GlobeVisibleTileSet({
    required this.zoom,
    required Iterable<GlobeTileCoordinate> tiles,
  }) : tiles = List.unmodifiable(tiles);

  /// A single XYZ zoom level selected for the current viewport.
  final int zoom;

  /// Visible XYZ tiles, ordered from the camera target outwards.
  final List<GlobeTileCoordinate> tiles;
}

/// Selects Web Mercator tiles that intersect the visible globe hemisphere.
///
/// The selector is renderer-independent: it does not load or decode tiles and
/// does not assume a provider. It samples the same camera orientation model as
/// [GlobeChartWidget], projects visible geographic samples into the viewport,
/// and deduplicates their canonical XYZ tile addresses.
abstract final class GlobeTileSelector {
  /// Returns the visible tile set for [camera] and [viewport].
  ///
  /// [maxTiles] bounds work for constrained devices. [zoomBias] can be used
  /// to prefer sharper (positive) or lighter (negative) tile levels. A
  /// non-positive viewport or tile budget returns an empty set.
  static GlobeVisibleTileSet select({
    required GlobeCamera camera,
    required Size viewport,
    required GlobeTileSourceMetadata source,
    int maxTiles = 256,
    int zoomBias = 0,
  }) {
    source.validate();
    if (viewport.isEmpty || maxTiles <= 0) {
      return GlobeVisibleTileSet(zoom: source.minZoom, tiles: const []);
    }

    final diameter = math.min(viewport.width, viewport.height) *
        .81 *
        camera.zoom.clamp(.65, 2.8).toDouble();
    final idealZoom = (math.log(
              math.max(1.0, math.pi * diameter / source.tileSize),
            ) /
            math.ln2)
        .floor() +
        zoomBias;
    final zoom = idealZoom.clamp(source.minZoom, source.maxZoom).toInt();
    final matrixSize = 1 << zoom;
    // Bound selector work even when a source advertises very high zooms.
    // Dense GPU renderers can refine this coarse request plan per frame.
    final sampleCount = math.min(matrixSize * 2, 256);
    final latitudeStep = 180.0 / sampleCount;
    final longitudeStep = 360.0 / sampleCount;
    final radius = math.min(viewport.width, viewport.height) * .405;
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final visible = <GlobeTileCoordinate>{};

    for (var latitude = -90.0;
        latitude <= 90.0 + 1e-9;
        latitude += latitudeStep) {
      for (var longitude = -180.0;
          longitude < 180.0;
          longitude += longitudeStep) {
        final projected = _project(
          GlobeCoordinate(latitude: latitude.clamp(-90.0, 90.0).toDouble(), longitude: longitude),
          camera,
          center,
          radius,
        );
        if (projected == null) continue;
        // Keep a one-tile screen margin so tiles crossing the viewport edge
        // are not omitted when the globe is zoomed or partially cropped.
        if (projected.dx < -source.tileSize ||
            projected.dx > viewport.width + source.tileSize ||
            projected.dy < -source.tileSize ||
            projected.dy > viewport.height + source.tileSize) {
          continue;
        }
        visible.add(
          GlobeTileMath.fromGeographic(
            latitude: latitude.clamp(-90.0, 90.0),
            longitude: longitude,
            zoom: zoom,
          ),
        );
      }
    }

    final target = GlobeTileMath.fromGeographic(
      latitude: camera.latitude.clamp(-90.0, 90.0).toDouble(),
      longitude: _normalizeLongitude(camera.longitude),
      zoom: zoom,
    );
    final ordered = visible.toList()
      ..sort((a, b) => _tileDistance(a, target).compareTo(_tileDistance(b, target)));
    if (ordered.length > maxTiles) {
      ordered.removeRange(maxTiles, ordered.length);
    }
    return GlobeVisibleTileSet(zoom: zoom, tiles: ordered);
  }

  static Offset? _project(
    GlobeCoordinate coordinate,
    GlobeCamera camera,
    Offset center,
    double radius,
  ) {
    final latitude = coordinate.latitude * math.pi / 180;
    final longitude = coordinate.longitude * math.pi / 180;
    final latitude0 = camera.latitude * math.pi / 180;
    final longitude0 = camera.longitude * math.pi / 180;
    final deltaLongitude = longitude - longitude0;
    final cosLatitude = math.cos(latitude);
    final x = cosLatitude * math.sin(deltaLongitude);
    final y = math.cos(latitude0) * math.sin(latitude) -
        math.sin(latitude0) * cosLatitude * math.cos(deltaLongitude);
    final z = math.sin(latitude0) * math.sin(latitude) +
        math.cos(latitude0) * cosLatitude * math.cos(deltaLongitude);

    final tilt = camera.tilt * math.pi / 180;
    final roll = camera.roll * math.pi / 180;
    final tiltedY = y * math.cos(tilt) - z * math.sin(tilt);
    final tiltedZ = y * math.sin(tilt) + z * math.cos(tilt);
    if (tiltedZ < 0) return null;

    final rolledX = x * math.cos(roll) - tiltedY * math.sin(roll);
    final rolledY = x * math.sin(roll) + tiltedY * math.cos(roll);
    final perspective = camera.perspective.clamp(0.0, .35).toDouble();
    final depthScale = 1 / (1 - tiltedZ * perspective);
    final projectedRadius =
        radius * camera.zoom.clamp(.65, 2.8).toDouble() * depthScale;
    return Offset(
      center.dx + projectedRadius * rolledX,
      center.dy - projectedRadius * rolledY,
    );
  }

  static double _normalizeLongitude(double longitude) {
    final normalized = (longitude + 180) % 360;
    return (normalized < 0 ? normalized + 360 : normalized) - 180;
  }

  static int _tileDistance(
    GlobeTileCoordinate tile,
    GlobeTileCoordinate target,
  ) {
    final dx = (tile.x - target.x).abs();
    final wrappedX = math.min(dx, (1 << tile.zoom) - dx).toInt();
    final dy = tile.y - target.y;
    return wrappedX * wrappedX + dy * dy;
  }
}
