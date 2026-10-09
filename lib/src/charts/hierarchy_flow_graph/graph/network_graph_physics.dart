import 'dart:math' as math;
import 'package:vector_math/vector_math_64.dart' as vmath;

import 'network_graph_types.dart';

/// Mutable spatial point used in physics simulation and 3D coordinates.
class NetworkSpatialNode {
  final String id;
  double x;
  double y;
  double z;
  final bool isFixed;

  NetworkSpatialNode({
    required this.id,
    required this.x,
    required this.y,
    this.z = 0.0,
    this.isFixed = false,
  });

  vmath.Vector3 toVector3() => vmath.Vector3(x, y, z);

  void setFromVector3(vmath.Vector3 v) {
    x = v.x;
    y = v.y;
    z = v.z;
  }
}

/// A connection pair between two node IDs for the physics simulation.
class NetworkPhysicsLink {
  final String sourceId;
  final String targetId;
  final double weight;

  const NetworkPhysicsLink({
    required this.sourceId,
    required this.targetId,
    this.weight = 1.0,
  });
}

/// Pure Dart 2D & 3D Force-Directed physics simulation engine.
///
/// Implements N-body Coulomb repulsion, Hooke spring attraction,
/// inward center gravity, velocity damping, and supports fixed/pinned nodes.
class NetworkGraphPhysicsEngine {
  final NetworkGraphPhysicsConfig config;

  const NetworkGraphPhysicsEngine({
    this.config = const NetworkGraphPhysicsConfig(),
  });

  /// Executes the simulation on [nodes] connected by [links].
  ///
  /// Set [is3D] to true to simulate in full 3D spatial coordinates (X, Y, Z).
  /// [pinnedNodeIds] specifies any nodes that should not move during simulation
  /// (e.g. actively dragged nodes or nodes with `isFixed == true`).
  void simulate({
    required List<NetworkSpatialNode> nodes,
    required List<NetworkPhysicsLink> links,
    bool is3D = false,
    Set<String> pinnedNodeIds = const {},
    int? iterationsOverride,
  }) {
    if (nodes.length <= 1) return;

    final steps = iterationsOverride ?? config.iterations;
    final nodeMap = {for (final n in nodes) n.id: n};
    final velocities = <String, vmath.Vector3>{
      for (final n in nodes) n.id: vmath.Vector3.zero(),
    };

    for (var iter = 0; iter < steps; iter++) {
      final forces = <String, vmath.Vector3>{
        for (final n in nodes) n.id: vmath.Vector3.zero(),
      };

      // 1. Coulomb repulsion between all pairs of nodes
      for (var i = 0; i < nodes.length; i++) {
        final node1 = nodes[i];
        for (var j = i + 1; j < nodes.length; j++) {
          final node2 = nodes[j];

          final dx = node1.x - node2.x;
          final dy = node1.y - node2.y;
          final dz = is3D ? (node1.z - node2.z) : 0.0;

          final distSq = math.max(
            config.minDistance * config.minDistance,
            dx * dx + dy * dy + dz * dz,
          );
          final dist = math.sqrt(distSq);

          final force = config.repulsionStrength / distSq;
          final fx = (dx / dist) * force;
          final fy = (dy / dist) * force;
          final fz = is3D ? ((dz / dist) * force) : 0.0;

          forces[node1.id]!.add(vmath.Vector3(fx, fy, fz));
          forces[node2.id]!.sub(vmath.Vector3(fx, fy, fz));
        }
      }

      // 2. Hooke spring attraction along connected links
      for (final link in links) {
        final source = nodeMap[link.sourceId];
        final target = nodeMap[link.targetId];
        if (source == null || target == null || source == target) continue;

        final dx = target.x - source.x;
        final dy = target.y - source.y;
        final dz = is3D ? (target.z - source.z) : 0.0;

        final dist = math.max(0.001, math.sqrt(dx * dx + dy * dy + dz * dz));
        final displacement = dist - config.springLength;
        final force = displacement * config.attractionStrength * link.weight;

        final fx = (dx / dist) * force;
        final fy = (dy / dist) * force;
        final fz = is3D ? ((dz / dist) * force) : 0.0;

        forces[source.id]!.add(vmath.Vector3(fx, fy, fz));
        forces[target.id]!.sub(vmath.Vector3(fx, fy, fz));
      }

      // 3. Centering gravity pull towards origin
      if (config.centerGravity > 0) {
        for (final node in nodes) {
          final gx = -node.x * config.centerGravity;
          final gy = -node.y * config.centerGravity;
          final gz = is3D ? (-node.z * config.centerGravity) : 0.0;
          forces[node.id]!.add(vmath.Vector3(gx, gy, gz));
        }
      }

      // 4. Velocity integration and position update
      for (final node in nodes) {
        if (node.isFixed || pinnedNodeIds.contains(node.id)) {
          velocities[node.id]!.setZero();
          continue;
        }

        final vel = velocities[node.id]!;
        vel.add(forces[node.id]!);
        vel.scale(config.damping);

        // Cap maximum velocity per step to avoid instability
        final speed = vel.length;
        const maxSpeed = 35.0;
        if (speed > maxSpeed) {
          vel.scale(maxSpeed / speed);
        }

        node.x += vel.x;
        node.y += vel.y;
        if (is3D) {
          node.z += vel.z;
        }
      }
    }
  }
}
