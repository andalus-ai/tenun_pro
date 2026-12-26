import 'package:material_ui/material_ui.dart';

import 'simple_network_graph_chart.dart';

/// Dimensions supported by the advanced network graph.
enum NetworkGraphDimension { twoD, threeD }

/// Layout algorithms supported by the network graph.
enum NetworkGraphLayout {
  radial,
  grouped,
  positioned,
  forceDirected,
  sphere,
  cylinder,
}

/// Edge line rendering style.
enum NetworkLinkStyle { solid, dashed, dotted }

/// Function signature for generating a custom vector [Path] for a node.
typedef NetworkNodeCustomPathBuilder =
    Path Function(Offset center, double radius);

/// Function signature for completely custom canvas rendering of a node.
typedef NetworkNodeCustomPainter =
    void Function(
      Canvas canvas,
      Offset center,
      double radius,
      Paint fillPaint,
      Paint borderPaint,
      double opacity,
      bool isActive,
    );

/// Geometric, card, or custom shape for rendered nodes.
enum NetworkNodeShape {
  /// Standard circular node (default).
  circle,

  /// Rounded card with title, subtitle, and badge.
  card,

  /// Capsule / pill shape.
  pill,

  /// 5-point star shape.
  star,

  /// Diamond / rhombus shape.
  diamond,

  /// Regular 6-sided hexagon shape.
  hexagon,

  /// Rounded square shape.
  square,

  /// Equilateral triangle shape.
  triangle,

  /// Completely custom geometric path or canvas painter via [customPath] or [customPainter].
  custom,
}

/// Target type for chart selection or hover events.
enum NetworkSelectionType { node, link }

/// Physics simulation parameters for 2D and 3D force-directed layout.
class NetworkGraphPhysicsConfig {
  /// Total simulation steps per auto-layout cycle.
  final int iterations;

  /// Coulomb repulsion strength between all node pairs.
  final double repulsionStrength;

  /// Hooke spring attraction strength along connected links.
  final double attractionStrength;

  /// Velocity damping coefficient (friction) between 0 and 1.
  final double damping;

  /// Inward centering gravitational pull towards coordinate (0, 0, 0).
  final double centerGravity;

  /// Rest/equilibrium length of edge springs.
  final double springLength;

  /// Minimum distance threshold to prevent numerical singularities.
  final double minDistance;

  const NetworkGraphPhysicsConfig({
    this.iterations = 60,
    this.repulsionStrength = 4800.0,
    this.attractionStrength = 0.025,
    this.damping = 0.88,
    this.centerGravity = 0.04,
    this.springLength = 80.0,
    this.minDistance = 5.0,
  }) : assert(iterations > 0),
       assert(repulsionStrength >= 0),
       assert(attractionStrength >= 0),
       assert(damping >= 0 && damping <= 1);

  NetworkGraphPhysicsConfig copyWith({
    int? iterations,
    double? repulsionStrength,
    double? attractionStrength,
    double? damping,
    double? centerGravity,
    double? springLength,
    double? minDistance,
  }) {
    return NetworkGraphPhysicsConfig(
      iterations: iterations ?? this.iterations,
      repulsionStrength: repulsionStrength ?? this.repulsionStrength,
      attractionStrength: attractionStrength ?? this.attractionStrength,
      damping: damping ?? this.damping,
      centerGravity: centerGravity ?? this.centerGravity,
      springLength: springLength ?? this.springLength,
      minDistance: minDistance ?? this.minDistance,
    );
  }
}

/// Node model for the advanced 2D/3D network graph.
///
/// Fully backwards-compatible with [SimpleNetworkNode] while adding 3D coordinates,
/// icons, subtitles, shapes, connectivity lists, and fixed-pinning support.
class AdvancedNetworkNode extends SimpleNetworkNode {
  /// Optional normalized or spatial Z coordinate (depth).
  final double? z;

  /// Secondary subtitle or descriptive text.
  final String? subtitle;

  /// Optional icon rendered inside the node.
  final IconData? icon;

  /// Visual shape geometry.
  final NetworkNodeShape shape;

  /// Whether this node's position is pinned and unaffected by force physics.
  final bool isFixed;

  /// Explicit list of target node IDs connected to this node.
  final List<String> connectedTo;

  /// Arbitrary custom metadata payload.
  final Map<String, dynamic>? metadata;

  /// Optional custom vector path builder for [NetworkNodeShape.custom] or custom boundary.
  final NetworkNodeCustomPathBuilder? customPath;

  /// Optional custom canvas painter for arbitrary node rendering.
  final NetworkNodeCustomPainter? customPainter;

  const AdvancedNetworkNode({
    required super.id,
    required super.label,
    super.value = 1,
    super.group,
    super.color,
    super.x,
    super.y,
    this.z,
    this.subtitle,
    this.icon,
    this.shape = NetworkNodeShape.circle,
    this.isFixed = false,
    this.connectedTo = const [],
    this.metadata,
    this.customPath,
    this.customPainter,
  });

  /// Creates an [AdvancedNetworkNode] from a base [SimpleNetworkNode].
  factory AdvancedNetworkNode.fromSimple(
    SimpleNetworkNode simple, {
    double? z,
    String? subtitle,
    IconData? icon,
    NetworkNodeShape shape = NetworkNodeShape.circle,
    bool isFixed = false,
    List<String> connectedTo = const [],
    Map<String, dynamic>? metadata,
    NetworkNodeCustomPathBuilder? customPath,
    NetworkNodeCustomPainter? customPainter,
  }) {
    if (simple is AdvancedNetworkNode) {
      return simple;
    }
    return AdvancedNetworkNode(
      id: simple.id,
      label: simple.label,
      value: simple.value,
      group: simple.group,
      color: simple.color,
      x: simple.x,
      y: simple.y,
      z: z,
      subtitle: subtitle,
      icon: icon,
      shape: shape,
      isFixed: isFixed,
      connectedTo: connectedTo,
      metadata: metadata,
      customPath: customPath,
      customPainter: customPainter,
    );
  }

  AdvancedNetworkNode copyWith({
    String? id,
    String? label,
    double? value,
    String? group,
    Color? color,
    double? x,
    double? y,
    double? z,
    String? subtitle,
    IconData? icon,
    NetworkNodeShape? shape,
    bool? isFixed,
    List<String>? connectedTo,
    Map<String, dynamic>? metadata,
    NetworkNodeCustomPathBuilder? customPath,
    NetworkNodeCustomPainter? customPainter,
  }) {
    return AdvancedNetworkNode(
      id: id ?? this.id,
      label: label ?? this.label,
      value: value ?? this.value,
      group: group ?? this.group,
      color: color ?? this.color,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      subtitle: subtitle ?? this.subtitle,
      icon: icon ?? this.icon,
      shape: shape ?? this.shape,
      isFixed: isFixed ?? this.isFixed,
      connectedTo: connectedTo ?? this.connectedTo,
      metadata: metadata ?? this.metadata,
      customPath: customPath ?? this.customPath,
      customPainter: customPainter ?? this.customPainter,
    );
  }
}

/// Link model for the advanced 2D/3D network graph.
///
/// Extends [SimpleNetworkLink] with customizable line styles (solid, dashed, dotted),
/// stroke widths, and curvature.
class AdvancedNetworkLink extends SimpleNetworkLink {
  /// Visual line style (solid, dashed, or dotted).
  final NetworkLinkStyle style;

  /// Custom explicit line stroke width override.
  final double? strokeWidth;

  /// Curvature bend of the edge (0.0 = straight line).
  final double curvature;

  const AdvancedNetworkLink({
    required super.source,
    required super.target,
    super.value = 1,
    super.label,
    super.color,
    super.directed,
    this.style = NetworkLinkStyle.solid,
    this.strokeWidth,
    this.curvature = 0.0,
  });

  /// Creates an [AdvancedNetworkLink] from a base [SimpleNetworkLink].
  factory AdvancedNetworkLink.fromSimple(
    SimpleNetworkLink simple, {
    NetworkLinkStyle style = NetworkLinkStyle.solid,
    double? strokeWidth,
    double curvature = 0.0,
  }) {
    if (simple is AdvancedNetworkLink) {
      return simple;
    }
    return AdvancedNetworkLink(
      source: simple.source,
      target: simple.target,
      value: simple.value,
      label: simple.label,
      color: simple.color,
      directed: simple.directed,
      style: style,
      strokeWidth: strokeWidth,
      curvature: curvature,
    );
  }

  AdvancedNetworkLink copyWith({
    String? source,
    String? target,
    double? value,
    String? label,
    Color? color,
    bool? directed,
    NetworkLinkStyle? style,
    double? strokeWidth,
    double curvature = 0.0,
  }) {
    return AdvancedNetworkLink(
      source: source ?? this.source,
      target: target ?? this.target,
      value: value ?? this.value,
      label: label ?? this.label,
      color: color ?? this.color,
      directed: directed ?? this.directed,
      style: style ?? this.style,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      curvature: curvature,
    );
  }
}

/// Selection object for clicked or hovered graph elements.
class AdvancedNetworkSelection {
  final NetworkSelectionType type;
  final AdvancedNetworkNode? node;
  final AdvancedNetworkLink? link;
  final int index;
  final double value;

  const AdvancedNetworkSelection.node({
    required this.node,
    required this.index,
    required this.value,
  }) : type = NetworkSelectionType.node,
       link = null;

  const AdvancedNetworkSelection.link({
    required this.link,
    required this.index,
    required this.value,
  }) : type = NetworkSelectionType.link,
       node = null;
}

typedef AdvancedNetworkValueFormatter = String Function(double value);
typedef AdvancedNetworkNodeTapCallback =
    void Function(AdvancedNetworkNode node, int index);
typedef AdvancedNetworkLinkTapCallback =
    void Function(AdvancedNetworkLink link, int index);
typedef AdvancedNetworkTooltipBuilder =
    Widget Function(
      BuildContext context,
      AdvancedNetworkSelection selection,
      String formattedValue,
    );

/// Categories of AI agent memory in cognitive/agentic architectures.
enum AgentMemoryType {
  /// Past interactions, user dialogue turns, and recorded event histories.
  episodic,

  /// Long-term factual knowledge, concepts, and world models.
  semantic,

  /// Execution policies, workflow rules, action skills, and procedures.
  procedural,

  /// Active short-term scratchpad, current task context, and transient tokens.
  working,

  /// Synthesized reflections, meta-cognition insights, and self-evaluations.
  reflection,

  /// Tracked person, user persona, object, or domain entity.
  entity,

  /// External tool execution outputs, schemas, and API responses.
  tool,

  /// Custom or domain-specific memory item.
  custom,
}

/// Specialized node for AI Agent Memory and Cognitive Knowledge Graphs.
class AgentMemoryNode extends AdvancedNetworkNode {
  /// The cognitive category of this memory node.
  final AgentMemoryType memoryType;

  /// Importance or salience weight from 0.0 (trivial) to 1.0 (critical).
  final double importance;

  /// Timestamp or formatted recency string of when the memory occurred or was updated.
  final String? recency;

  /// Number of times this memory was retrieved or activated.
  final int accessCount;

  /// Confidence score (0.0 to 1.0) of this fact or reflection.
  final double? confidence;

  /// Categorical or semantic search tags.
  final List<String> tags;

  const AgentMemoryNode({
    required super.id,
    required super.label,
    super.value = 1,
    super.group,
    super.color,
    super.x,
    super.y,
    super.z,
    super.subtitle,
    super.icon,
    super.shape = NetworkNodeShape.circle,
    super.isFixed = false,
    super.connectedTo = const [],
    super.metadata,
    super.customPath,
    super.customPainter,
    this.memoryType = AgentMemoryType.semantic,
    this.importance = 0.5,
    this.recency,
    this.accessCount = 1,
    this.confidence,
    this.tags = const [],
  });

  /// Resolves an appropriate default icon for this agent memory type.
  static IconData defaultIconForType(AgentMemoryType type) {
    switch (type) {
      case AgentMemoryType.episodic:
        return Icons.history;
      case AgentMemoryType.semantic:
        return Icons.menu_book;
      case AgentMemoryType.procedural:
        return Icons.account_tree;
      case AgentMemoryType.working:
        return Icons.psychology;
      case AgentMemoryType.reflection:
        return Icons.lightbulb;
      case AgentMemoryType.entity:
        return Icons.person;
      case AgentMemoryType.tool:
        return Icons.build;
      case AgentMemoryType.custom:
        return Icons.hub;
    }
  }

  /// Resolves a distinct color for this agent memory type.
  static Color defaultColorForType(AgentMemoryType type) {
    switch (type) {
      case AgentMemoryType.episodic:
        return const Color(0xFF0284C7); // Sky Blue
      case AgentMemoryType.semantic:
        return const Color(0xFF10B981); // Emerald Green
      case AgentMemoryType.procedural:
        return const Color(0xFF8B5CF6); // Purple
      case AgentMemoryType.working:
        return const Color(0xFFF59E0B); // Amber
      case AgentMemoryType.reflection:
        return const Color(0xFFEC4899); // Pink / Magenta
      case AgentMemoryType.entity:
        return const Color(0xFF6366F1); // Indigo
      case AgentMemoryType.tool:
        return const Color(0xFF14B8A6); // Teal
      case AgentMemoryType.custom:
        return const Color(0xFF64748B); // Slate
    }
  }

  /// Human-readable label of the memory type.
  String get memoryTypeLabel {
    switch (memoryType) {
      case AgentMemoryType.episodic:
        return 'Episodic Memory';
      case AgentMemoryType.semantic:
        return 'Semantic Fact';
      case AgentMemoryType.procedural:
        return 'Procedural Skill';
      case AgentMemoryType.working:
        return 'Working Memory';
      case AgentMemoryType.reflection:
        return 'Reflection';
      case AgentMemoryType.entity:
        return 'Entity';
      case AgentMemoryType.tool:
        return 'Tool Result';
      case AgentMemoryType.custom:
        return 'Memory';
    }
  }

  @override
  AgentMemoryNode copyWith({
    String? id,
    String? label,
    double? value,
    String? group,
    Color? color,
    double? x,
    double? y,
    double? z,
    String? subtitle,
    IconData? icon,
    NetworkNodeShape? shape,
    bool? isFixed,
    List<String>? connectedTo,
    Map<String, dynamic>? metadata,
    NetworkNodeCustomPathBuilder? customPath,
    NetworkNodeCustomPainter? customPainter,
    AgentMemoryType? memoryType,
    double? importance,
    String? recency,
    int? accessCount,
    double? confidence,
    List<String>? tags,
  }) {
    return AgentMemoryNode(
      id: id ?? this.id,
      label: label ?? this.label,
      value: value ?? this.value,
      group: group ?? this.group,
      color: color ?? this.color,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      subtitle: subtitle ?? this.subtitle,
      icon: icon ?? this.icon,
      shape: shape ?? this.shape,
      isFixed: isFixed ?? this.isFixed,
      connectedTo: connectedTo ?? this.connectedTo,
      metadata: metadata ?? this.metadata,
      customPath: customPath ?? this.customPath,
      customPainter: customPainter ?? this.customPainter,
      memoryType: memoryType ?? this.memoryType,
      importance: importance ?? this.importance,
      recency: recency ?? this.recency,
      accessCount: accessCount ?? this.accessCount,
      confidence: confidence ?? this.confidence,
      tags: tags ?? this.tags,
    );
  }
}

/// A semantic relationship or knowledge graph triple edge (Subject -> Predicate -> Object).
class KnowledgeGraphLink extends AdvancedNetworkLink {
  /// The semantic relationship predicate (e.g. "recalls", "caused_by", "relates_to", "subgoal_of").
  final String predicate;

  /// Optional similarity or association weight (0.0 to 1.0).
  final double? similarity;

  const KnowledgeGraphLink({
    required super.source,
    required super.target,
    required this.predicate,
    super.value = 1,
    super.color,
    this.similarity,
    super.directed = true,
    super.style = NetworkLinkStyle.solid,
    super.strokeWidth,
    super.curvature = 0.0,
  }) : super(label: predicate);
}

/// Relationship types for social networks and community graphs.
enum SocialRelationshipType {
  follows,
  friend,
  collaborator,
  mutual,
  mentor,
  family,
  custom,
}

/// Specialized node for social graphs, community maps, and people networks.
class SocialNode extends AdvancedNetworkNode {
  /// User handle or screen name (e.g. "@alice", "bob_dev").
  final String? handle;

  /// Display initials if no image is available (e.g. "AK").
  final String? initials;

  /// Whether the profile has a verified badge.
  final bool isVerified;

  /// Activity or online status color (e.g. green for online).
  final Color? statusColor;

  /// Relative influence, follower count, or eigenvector centrality score.
  final double influenceScore;

  /// Community, team, or department partition.
  final String? community;

  const SocialNode({
    required super.id,
    required super.label,
    super.value = 1,
    super.group,
    super.color,
    super.x,
    super.y,
    super.z,
    super.subtitle,
    super.icon = Icons.person,
    super.shape = NetworkNodeShape.circle,
    super.isFixed = false,
    super.connectedTo = const [],
    super.metadata,
    super.customPath,
    super.customPainter,
    this.handle,
    this.initials,
    this.isVerified = false,
    this.statusColor,
    this.influenceScore = 0.5,
    this.community,
  });

  @override
  SocialNode copyWith({
    String? id,
    String? label,
    double? value,
    String? group,
    Color? color,
    double? x,
    double? y,
    double? z,
    String? subtitle,
    IconData? icon,
    NetworkNodeShape? shape,
    bool? isFixed,
    List<String>? connectedTo,
    Map<String, dynamic>? metadata,
    NetworkNodeCustomPathBuilder? customPath,
    NetworkNodeCustomPainter? customPainter,
    String? handle,
    String? initials,
    bool? isVerified,
    Color? statusColor,
    double? influenceScore,
    String? community,
  }) {
    return SocialNode(
      id: id ?? this.id,
      label: label ?? this.label,
      value: value ?? this.value,
      group: group ?? this.group,
      color: color ?? this.color,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      subtitle: subtitle ?? this.subtitle,
      icon: icon ?? this.icon,
      shape: shape ?? this.shape,
      isFixed: isFixed ?? this.isFixed,
      connectedTo: connectedTo ?? this.connectedTo,
      metadata: metadata ?? this.metadata,
      customPath: customPath ?? this.customPath,
      customPainter: customPainter ?? this.customPainter,
      handle: handle ?? this.handle,
      initials: initials ?? this.initials,
      isVerified: isVerified ?? this.isVerified,
      statusColor: statusColor ?? this.statusColor,
      influenceScore: influenceScore ?? this.influenceScore,
      community: community ?? this.community,
    );
  }
}

/// A social connection edge between two people, organizations, or accounts.
class SocialLink extends AdvancedNetworkLink {
  /// The specific social relationship category.
  final SocialRelationshipType relationshipType;

  /// Interaction frequency or connection strength (0.0 to 1.0).
  final double interactionStrength;

  /// Whether the connection is mutual (bidirectional).
  final bool isMutual;

  const SocialLink({
    required super.source,
    required super.target,
    this.relationshipType = SocialRelationshipType.follows,
    super.value = 1,
    super.label,
    super.color,
    this.interactionStrength = 0.5,
    this.isMutual = false,
    super.style = NetworkLinkStyle.solid,
    super.strokeWidth,
    super.curvature = 0.0,
  }) : super(directed: !isMutual);
}
