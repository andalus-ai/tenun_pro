import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'globe_chart.dart';
import 'globe_raster_image_cache.dart';
import 'globe_tiles.dart';

/// A projected triangle mesh for one raster tile on the globe surface.
///
/// Texture coordinates are expressed in decoded-image pixels, not normalized
/// UVs. This allows an ancestor-tile lease to sample only its child
/// [GlobeRasterTileLease.sourceRect].
class GlobeRasterTileMesh {
  GlobeRasterTileMesh({
    required Iterable<ui.Offset> positions,
    required Iterable<ui.Offset> textureCoordinates,
    required Iterable<int> indices,
  }) : positions = List.unmodifiable(positions),
       textureCoordinates = List.unmodifiable(textureCoordinates),
       indices = List.unmodifiable(indices) {
    if (this.positions.length != this.textureCoordinates.length) {
      throw ArgumentError('Position and texture-coordinate counts must match.');
    }
    if (this.indices.any((index) => index < 0 || index >= this.positions.length)) {
      throw ArgumentError('Mesh indices must reference an existing vertex.');
    }
  }

  final List<ui.Offset> positions;
  final List<ui.Offset> textureCoordinates;
  final List<int> indices;

  int get triangleCount => indices.length ~/ 3;
  bool get isEmpty => indices.isEmpty;
}

/// Builds a curved, camera-projected mesh for a Web Mercator XYZ raster tile.
///
/// Tile rows are sampled in Mercator space and converted back to latitude
/// before spherical projection. This is important: linearly interpolating
/// latitude would stretch the high-latitude parts of Web Mercator tiles.
/// Triangles crossing the horizon are clipped by finding their visibility
/// boundary, rather than dropping an entire partially visible cell.
abstract final class GlobeRasterTileMeshBuilder {
  static const int maxSubdivisions = 64;

  static GlobeRasterTileMesh build({
    required GlobeTileCoordinate tile,
    required GlobeRasterTileLease lease,
    required GlobeProjectedPoint Function(GlobeCoordinate) project,
    int subdivisions = 16,
    int horizonIterations = 18,
  }) {
    GlobeTileMath.bounds(tile);
    if (lease.requestedTile != tile) {
      throw ArgumentError('The image lease must have been acquired for this tile.');
    }
    if (subdivisions < 1 || subdivisions > maxSubdivisions) {
      throw RangeError.range(subdivisions, 1, maxSubdivisions, 'subdivisions');
    }
    if (horizonIterations < 1 || horizonIterations > 32) {
      throw RangeError.range(horizonIterations, 1, 32, 'horizonIterations');
    }

    final source = lease.sourceRect;
    final tileSize = 1 << tile.zoom;
    final points = <_RasterMeshVertex>[];

    _RasterMeshVertex vertex(double u, double v) {
      final mercatorY = math.pi * (1 - 2 * (tile.y + v) / tileSize);
      final latitude = math.atan(math.sinh(mercatorY)) * 180 / math.pi;
      final bounds = GlobeTileMath.bounds(tile);
      final coordinate = GlobeCoordinate(
        latitude: latitude,
        longitude: bounds.west + (bounds.east - bounds.west) * u,
      );
      final projected = project(coordinate);
      return _RasterMeshVertex(
        coordinate: coordinate,
        position: projected.position,
        texture: ui.Offset(
          source.left + source.width * u,
          source.top + source.height * v,
        ),
        visible: projected.isVisible,
      );
    }

    final grid = List.generate(
      subdivisions + 1,
      (y) => List.generate(subdivisions + 1, (x) {
        return vertex(x / subdivisions, y / subdivisions);
      }),
    );

    for (var y = 0; y < subdivisions; y++) {
      for (var x = 0; x < subdivisions; x++) {
        final topLeft = grid[y][x];
        final topRight = grid[y][x + 1];
        final bottomRight = grid[y + 1][x + 1];
        final bottomLeft = grid[y + 1][x];
        _appendClippedTriangle(
          [topLeft, topRight, bottomRight],
          project,
          horizonIterations,
          points,
        );
        _appendClippedTriangle(
          [topLeft, bottomRight, bottomLeft],
          project,
          horizonIterations,
          points,
        );
      }
    }

    final positions = <ui.Offset>[];
    final textures = <ui.Offset>[];
    final indices = <int>[];
    for (final point in points) {
      positions.add(point.position);
      textures.add(point.texture);
      indices.add(indices.length);
    }
    return GlobeRasterTileMesh(
      positions: positions,
      textureCoordinates: textures,
      indices: indices,
    );
  }

  static void _appendClippedTriangle(
    List<_RasterMeshVertex> triangle,
    GlobeProjectedPoint Function(GlobeCoordinate) project,
    int iterations,
    List<_RasterMeshVertex> output,
  ) {
    final clipped = <_RasterMeshVertex>[];
    var previous = triangle.last;
    for (final current in triangle) {
      if (current.visible) {
        if (!previous.visible) {
          clipped.add(_horizonIntersection(previous, current, project, iterations));
        }
        clipped.add(current);
      } else if (previous.visible) {
        clipped.add(_horizonIntersection(previous, current, project, iterations));
      }
      previous = current;
    }
    if (clipped.length < 3) return;

    // Fan triangulation of the clipped convex polygon. Vertices are duplicated
    // intentionally so each triangle remains a simple independent draw unit.
    for (var i = 1; i < clipped.length - 1; i++) {
      output
        ..add(clipped[0])
        ..add(clipped[i])
        ..add(clipped[i + 1]);
    }
  }

  static _RasterMeshVertex _horizonIntersection(
    _RasterMeshVertex a,
    _RasterMeshVertex b,
    GlobeProjectedPoint Function(GlobeCoordinate) project,
    int iterations,
  ) {
    var low = 0.0;
    var high = 1.0;
    var best = a.visible ? a : b;
    for (var i = 0; i < iterations; i++) {
      final t = (low + high) / 2;
      final coordinate = GlobeCoordinate(
        latitude: _lerp(a.coordinate.latitude, b.coordinate.latitude, t),
        longitude: _lerp(a.coordinate.longitude, b.coordinate.longitude, t),
      );
      final projected = project(coordinate);
      final texture = ui.Offset(
        _lerp(a.texture.dx, b.texture.dx, t),
        _lerp(a.texture.dy, b.texture.dy, t),
      );
      final candidate = _RasterMeshVertex(
        coordinate: coordinate,
        position: projected.position,
        texture: texture,
        visible: projected.isVisible,
      );
      best = candidate;
      if (projected.isVisible == a.visible) {
        low = t;
      } else {
        high = t;
      }
    }
    return best;
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

class _RasterMeshVertex {
  const _RasterMeshVertex({
    required this.coordinate,
    required this.position,
    required this.texture,
    required this.visible,
  });

  final GlobeCoordinate coordinate;
  final ui.Offset position;
  final ui.Offset texture;
  final bool visible;
}

/// Draws a tile lease as a textured spherical mesh using Flutter Canvas.
///
/// This is a software Canvas path, not a custom GPU shader or a 3D scene
/// backend. The caller owns the lease and must release it after the frame or
/// paint lifecycle in which it is used. Clip the canvas to the globe's sphere
/// before calling when the projection's visible hemisphere does not itself
/// provide a circular viewport boundary.
abstract final class GlobeRasterTileCanvasRenderer {
  static int paint({
    required ui.Canvas canvas,
    required GlobeTileCoordinate tile,
    required GlobeRasterTileLease lease,
    required GlobeProjectedPoint Function(GlobeCoordinate) project,
    int subdivisions = 16,
    ui.FilterQuality filterQuality = ui.FilterQuality.medium,
  }) {
    final mesh = GlobeRasterTileMeshBuilder.build(
      tile: tile,
      lease: lease,
      project: project,
      subdivisions: subdivisions,
    );
    if (mesh.isEmpty) return 0;

    final vertices = ui.Vertices(
      ui.VertexMode.triangles,
      mesh.positions,
      textureCoordinates: mesh.textureCoordinates,
      indices: Uint16List.fromList(mesh.indices),
    );
    final paint = ui.Paint()
      ..isAntiAlias = true
      ..filterQuality = filterQuality
      ..shader = ui.ImageShader(
        lease.image,
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Float64List.fromList(const [
          1, 0, 0, 0,
          0, 1, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
      );
    canvas.drawVertices(vertices, ui.BlendMode.srcOver, paint);
    vertices.dispose();
    return mesh.triangleCount;
  }
}
