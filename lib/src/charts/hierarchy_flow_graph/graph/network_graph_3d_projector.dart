import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' as vmath;

import 'network_graph_types.dart';

/// Represents a node projected into 2D screen space with 3D depth attributes.
class ProjectedNetworkNode {
  final AdvancedNetworkNode node;
  final double x;
  final double y;
  final double z;
  final double scale;
  final double opacity;
  final Offset screenOffset;
  final double radius;

  const ProjectedNetworkNode({
    required this.node,
    required this.x,
    required this.y,
    required this.z,
    required this.scale,
    required this.opacity,
    required this.screenOffset,
    required this.radius,
  });
}

/// Represents an edge projected between two projected nodes.
class ProjectedNetworkLink {
  final AdvancedNetworkLink link;
  final ProjectedNetworkNode source;
  final ProjectedNetworkNode target;
  final double depth;
  final double opacity;

  const ProjectedNetworkLink({
    required this.link,
    required this.source,
    required this.target,
    required this.depth,
    required this.opacity,
  });
}

/// Mathematics and perspective projection utility for 2D and 3D network graphs.
class NetworkGraph3DProjector {
  const NetworkGraph3DProjector();

  /// Creates a rotation [Matrix4] around X (pitch) and Y (yaw) axes.
  static vmath.Matrix4 createRotationMatrix(
    double rotationX,
    double rotationY,
  ) {
    final matrix = vmath.Matrix4.identity();
    matrix.rotateX(rotationX);
    matrix.rotateY(rotationY);
    return matrix;
  }

  /// Maps 3D depth [z] to perspective scale factor.
  static double mapZToScale(double z) {
    final factor = (z + 320.0) / 640.0;
    return factor.clamp(0.45, 1.6);
  }

  /// Maps 3D depth [z] to perspective opacity (depth cueing / atmospheric fade).
  static double mapZToOpacity(double z) {
    final factor = (z + 320.0) / 640.0;
    return factor.clamp(0.35, 1.0);
  }

  /// Projects [nodes] with coordinates `(x, y, z)` into screen space.
  List<ProjectedNetworkNode> projectNodes({
    required List<AdvancedNetworkNode> nodes,
    required Map<String, vmath.Vector3> positions,
    required bool is3D,
    required double rotationX,
    required double rotationY,
    required double zoom,
    required Offset panOffset,
    required Size canvasSize,
    required double minRadius,
    required double maxRadius,
    required double maxNodeValue,
  }) {
    final matrix = is3D ? createRotationMatrix(rotationX, rotationY) : null;
    final center = Offset(canvasSize.width / 2, canvasSize.height / 2);

    final projected = <ProjectedNetworkNode>[];
    for (final node in nodes) {
      final pos = positions[node.id] ?? vmath.Vector3.zero();

      double projX;
      double projY;
      double projZ;

      if (is3D && matrix != null) {
        final transformed = matrix.transformed3(pos);
        projX = transformed.x;
        projY = transformed.y;
        projZ = transformed.z;
      } else {
        projX = pos.x;
        projY = pos.y;
        projZ = pos.z;
      }

      final pScale = is3D ? mapZToScale(projZ) : 1.0;
      final pOpacity = is3D ? mapZToOpacity(projZ) : 1.0;

      final screenOffset = Offset(
        center.dx + panOffset.dx + (projX * zoom),
        center.dy + panOffset.dy + (projY * zoom),
      );

      final valRatio = maxNodeValue <= 0
          ? 0.5
          : (node.value / maxNodeValue).clamp(0.0, 1.0);
      final baseRadius = minRadius + (maxRadius - minRadius) * valRatio;
      final finalRadius = baseRadius * pScale * zoom;

      projected.add(
        ProjectedNetworkNode(
          node: node,
          x: projX,
          y: projY,
          z: projZ,
          scale: pScale,
          opacity: pOpacity,
          screenOffset: screenOffset,
          radius: finalRadius,
        ),
      );
    }

    return projected;
  }

  /// Projects links between [projectedNodes].
  List<ProjectedNetworkLink> projectLinks({
    required List<AdvancedNetworkLink> links,
    required List<ProjectedNetworkNode> projectedNodes,
    required bool is3D,
  }) {
    final nodeById = {for (final p in projectedNodes) p.node.id: p};
    final projected = <ProjectedNetworkLink>[];

    for (final link in links) {
      final source = nodeById[link.source];
      final target = nodeById[link.target];
      if (source == null || target == null) continue;

      final avgDepth = (source.z + target.z) / 2;
      final opacity = is3D ? mapZToOpacity(avgDepth) : 1.0;

      projected.add(
        ProjectedNetworkLink(
          link: link,
          source: source,
          target: target,
          depth: avgDepth,
          opacity: opacity,
        ),
      );
    }

    return projected;
  }

  /// Hit-tests a screen [touchPosition] against projected nodes.
  ///
  /// Evaluates front-to-back by $z$-order in 3D mode.
  ProjectedNetworkNode? hitTestNode({
    required Offset touchPosition,
    required List<ProjectedNetworkNode> projectedNodes,
    double extraPadding = 8.0,
  }) {
    // Sort front to back (largest Z first)
    final sorted = List<ProjectedNetworkNode>.from(projectedNodes)
      ..sort((a, b) => b.z.compareTo(a.z));

    for (final proj in sorted) {
      final distance = (proj.screenOffset - touchPosition).distance;
      if (distance <= proj.radius + extraPadding) {
        return proj;
      }
    }
    return null;
  }

  /// Hit-tests a screen [touchPosition] against projected links.
  ProjectedNetworkLink? hitTestLink({
    required Offset touchPosition,
    required List<ProjectedNetworkLink> projectedLinks,
    double hitThreshold = 8.0,
  }) {
    // Sort front to back
    final sorted = List<ProjectedNetworkLink>.from(projectedLinks)
      ..sort((a, b) => b.depth.compareTo(a.depth));

    for (final link in sorted) {
      final d = distanceToSegment(
        touchPosition,
        link.source.screenOffset,
        link.target.screenOffset,
      );
      if (d <= hitThreshold) {
        return link;
      }
    }
    return null;
  }

  /// Computes distance from point [p] to segment [a]-[b].
  static double distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final ab2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (ab2 <= 0) return (p - a).distance;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / ab2).clamp(0.0, 1.0);
    final closest = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (p - closest).distance;
  }
}
