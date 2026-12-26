import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' as vmath;

import 'package:tenun_core/core/chart_api_options.dart';
import 'package:tenun_core/core/chart_api_surface.dart';
import 'package:tenun/charts/bar/simple_bar_chart.dart';

import 'network_graph_3d_projector.dart';
import 'network_graph_physics.dart';
import 'network_graph_types.dart';
import 'simple_network_graph_chart.dart';

/// An interactive, domain-agnostic 2D & 3D Network Graph chart for Flutter.
///
/// Features:
/// - Perspective 3D and planar 2D rendering with animated transitions.
/// - Full interactive gestures: 3D orbit rotation, 2D pan, pinch-to-zoom, and mouse wheel zoom.
/// - Direct node dragging and rearrangement in 2D and 3D.
/// - Pure Dart Force-Directed physics auto-layout.
/// - Node collapse and expand interactions.
/// - Floating glassmorphism toolbar (3D toggle, auto-rotate, auto-layout, zoom, reset, collapse).
/// - Multiple node shapes (circle, card, pill, star), icons, gradients, and pulse rings.
/// - Customizable link styles (solid, dashed, dotted), arrowheads, and glow highlights.
/// - 100% interoperability with [SimpleNetworkNode] and [SimpleNetworkLink].
class AdvancedNetworkGraphChart extends StatefulWidget {
  static const EdgeInsets _defaultPadding = EdgeInsets.fromLTRB(20, 20, 20, 20);

  final List<AdvancedNetworkNode> nodes;
  final List<AdvancedNetworkLink> links;
  final NetworkGraphLayout layout;
  final NetworkGraphDimension dimension;
  final SimpleBarChartStyle style;
  final double height;
  final EdgeInsets padding;
  final Color? nodeColor;
  final Color? linkColor;
  final Color? activeColor;
  final Color? labelColor;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final bool directed;
  final bool showLabels;
  final bool showValues;
  final bool showLinkLabels;
  final bool showLegend;
  final bool showGroupHulls;
  final bool showTooltip;
  final bool showActiveItem;
  final bool showControls;
  final bool enable3D;
  final bool is3D;
  final bool autoRotate;
  final bool enableDrag;
  final double minNodeRadius;
  final double maxNodeRadius;
  final double minLinkWidth;
  final double maxLinkWidth;
  final double linkOpacity;
  final NetworkGraphPhysicsConfig physicsConfig;
  final AdvancedNetworkValueFormatter? valueFormatter;
  final AdvancedNetworkNodeTapCallback? onNodeTap;
  final AdvancedNetworkLinkTapCallback? onLinkTap;
  final AdvancedNetworkTooltipBuilder? tooltipBuilder;
  final WidgetBuilder? emptyBuilder;
  final String? semanticLabel;
  final bool excludeFromSemantics;
  final Duration animationDuration;
  final Curve animationCurve;

  const AdvancedNetworkGraphChart({
    super.key,
    required this.nodes,
    required this.links,
    this.layout = NetworkGraphLayout.radial,
    this.dimension = NetworkGraphDimension.twoD,
    this.style = SimpleBarChartStyle.elegant,
    this.height = 360,
    this.padding = _defaultPadding,
    this.nodeColor,
    this.linkColor,
    this.activeColor,
    this.labelColor,
    this.labelStyle,
    this.valueStyle,
    this.directed = false,
    this.showLabels = true,
    this.showValues = false,
    this.showLinkLabels = false,
    this.showLegend = true,
    this.showGroupHulls = true,
    this.showTooltip = true,
    this.showActiveItem = true,
    this.showControls = true,
    this.enable3D = true,
    this.is3D = false,
    this.autoRotate = false,
    this.enableDrag = true,
    this.minNodeRadius = 12,
    this.maxNodeRadius = 26,
    this.minLinkWidth = 1.4,
    this.maxLinkWidth = 5.0,
    this.linkOpacity = 0.45,
    this.physicsConfig = const NetworkGraphPhysicsConfig(),
    this.valueFormatter,
    this.onNodeTap,
    this.onLinkTap,
    this.tooltipBuilder,
    this.emptyBuilder,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.animationDuration = const Duration(milliseconds: 700),
    this.animationCurve = Curves.easeOutCubic,
  }) : assert(height > 0),
       assert(minNodeRadius > 0),
       assert(maxNodeRadius >= minNodeRadius),
       assert(minLinkWidth > 0),
       assert(maxLinkWidth >= minLinkWidth),
       assert(linkOpacity >= 0 && linkOpacity <= 1);

  /// Convenience constructor allowing base [SimpleNetworkNode] and [SimpleNetworkLink] inputs.
  factory AdvancedNetworkGraphChart.fromSimple({
    Key? key,
    required List<SimpleNetworkNode> nodes,
    required List<SimpleNetworkLink> links,
    NetworkGraphLayout layout = NetworkGraphLayout.radial,
    NetworkGraphDimension dimension = NetworkGraphDimension.twoD,
    SimpleBarChartStyle style = SimpleBarChartStyle.elegant,
    double height = 360,
    EdgeInsets padding = _defaultPadding,
    Color? nodeColor,
    Color? linkColor,
    Color? activeColor,
    Color? labelColor,
    TextStyle? labelStyle,
    TextStyle? valueStyle,
    bool directed = false,
    bool showLabels = true,
    bool showValues = false,
    bool showLinkLabels = false,
    bool showLegend = true,
    bool showGroupHulls = true,
    bool showTooltip = true,
    bool showActiveItem = true,
    bool showControls = true,
    bool enable3D = true,
    bool is3D = false,
    bool autoRotate = false,
    bool enableDrag = true,
    double minNodeRadius = 12,
    double maxNodeRadius = 26,
    double minLinkWidth = 1.4,
    double maxLinkWidth = 5.0,
    double linkOpacity = 0.45,
    NetworkGraphPhysicsConfig physicsConfig = const NetworkGraphPhysicsConfig(),
    AdvancedNetworkValueFormatter? valueFormatter,
    AdvancedNetworkNodeTapCallback? onNodeTap,
    AdvancedNetworkLinkTapCallback? onLinkTap,
    AdvancedNetworkTooltipBuilder? tooltipBuilder,
    WidgetBuilder? emptyBuilder,
    String? semanticLabel,
    bool excludeFromSemantics = false,
    Duration animationDuration = const Duration(milliseconds: 700),
    Curve animationCurve = Curves.easeOutCubic,
  }) {
    return AdvancedNetworkGraphChart(
      key: key,
      nodes: nodes.map((n) => AdvancedNetworkNode.fromSimple(n)).toList(),
      links: links.map((l) => AdvancedNetworkLink.fromSimple(l)).toList(),
      layout: layout,
      dimension: dimension,
      style: style,
      height: height,
      padding: padding,
      nodeColor: nodeColor,
      linkColor: linkColor,
      activeColor: activeColor,
      labelColor: labelColor,
      labelStyle: labelStyle,
      valueStyle: valueStyle,
      directed: directed,
      showLabels: showLabels,
      showValues: showValues,
      showLinkLabels: showLinkLabels,
      showLegend: showLegend,
      showGroupHulls: showGroupHulls,
      showTooltip: showTooltip,
      showActiveItem: showActiveItem,
      showControls: showControls,
      enable3D: enable3D,
      is3D: is3D,
      autoRotate: autoRotate,
      enableDrag: enableDrag,
      minNodeRadius: minNodeRadius,
      maxNodeRadius: maxNodeRadius,
      minLinkWidth: minLinkWidth,
      maxLinkWidth: maxLinkWidth,
      linkOpacity: linkOpacity,
      physicsConfig: physicsConfig,
      valueFormatter: valueFormatter,
      onNodeTap: onNodeTap,
      onLinkTap: onLinkTap,
      tooltipBuilder: tooltipBuilder,
      emptyBuilder: emptyBuilder,
      semanticLabel: semanticLabel,
      excludeFromSemantics: excludeFromSemantics,
      animationDuration: animationDuration,
      animationCurve: animationCurve,
    );
  }

  /// Specialized factory for AI Agent Memory (episodic, semantic, procedural, working memory, reflections).
  factory AdvancedNetworkGraphChart.agentMemory({
    Key? key,
    required List<AgentMemoryNode> memories,
    required List<AdvancedNetworkLink> associations,
    NetworkGraphLayout layout = NetworkGraphLayout.forceDirected,
    NetworkGraphDimension dimension = NetworkGraphDimension.twoD,
    SimpleBarChartStyle style = SimpleBarChartStyle.modern,
    double height = 400,
    EdgeInsets padding = _defaultPadding,
    bool is3D = false,
    bool autoRotate = false,
    bool showLinkLabels = true,
    bool showControls = true,
    double minNodeRadius = 16,
    double maxNodeRadius = 30,
    AdvancedNetworkNodeTapCallback? onNodeTap,
    AdvancedNetworkLinkTapCallback? onLinkTap,
    AdvancedNetworkTooltipBuilder? tooltipBuilder,
  }) {
    final enhancedNodes = memories.map((m) {
      return m.copyWith(
        color: m.color ?? AgentMemoryNode.defaultColorForType(m.memoryType),
        icon: m.icon ?? AgentMemoryNode.defaultIconForType(m.memoryType),
        shape: m.shape,
      );
    }).toList();

    return AdvancedNetworkGraphChart(
      key: key,
      nodes: enhancedNodes,
      links: associations,
      layout: layout,
      dimension: dimension,
      style: style,
      height: height,
      padding: padding,
      is3D: is3D,
      autoRotate: autoRotate,
      directed: true,
      showLinkLabels: showLinkLabels,
      showControls: showControls,
      minNodeRadius: minNodeRadius,
      maxNodeRadius: maxNodeRadius,
      onNodeTap: onNodeTap,
      onLinkTap: onLinkTap,
      tooltipBuilder: tooltipBuilder,
    );
  }

  /// Specialized factory for general Knowledge Graphs (Subject -> Predicate -> Object).
  factory AdvancedNetworkGraphChart.knowledgeGraph({
    Key? key,
    required List<AdvancedNetworkNode> entities,
    required List<KnowledgeGraphLink> triples,
    NetworkGraphLayout layout = NetworkGraphLayout.forceDirected,
    NetworkGraphDimension dimension = NetworkGraphDimension.twoD,
    SimpleBarChartStyle style = SimpleBarChartStyle.professional,
    double height = 400,
    EdgeInsets padding = _defaultPadding,
    bool is3D = false,
    bool autoRotate = false,
    bool showLinkLabels = true,
    bool showControls = true,
    double minNodeRadius = 14,
    double maxNodeRadius = 28,
    AdvancedNetworkNodeTapCallback? onNodeTap,
    AdvancedNetworkLinkTapCallback? onLinkTap,
    AdvancedNetworkTooltipBuilder? tooltipBuilder,
  }) {
    return AdvancedNetworkGraphChart(
      key: key,
      nodes: entities,
      links: triples,
      layout: layout,
      dimension: dimension,
      style: style,
      height: height,
      padding: padding,
      is3D: is3D,
      autoRotate: autoRotate,
      directed: true,
      showLinkLabels: showLinkLabels,
      showControls: showControls,
      minNodeRadius: minNodeRadius,
      maxNodeRadius: maxNodeRadius,
      onNodeTap: onNodeTap,
      onLinkTap: onLinkTap,
      tooltipBuilder: tooltipBuilder,
    );
  }

  /// Specialized factory for Social Graphs and community networks.
  factory AdvancedNetworkGraphChart.social({
    Key? key,
    required List<SocialNode> members,
    required List<SocialLink> connections,
    NetworkGraphLayout layout = NetworkGraphLayout.forceDirected,
    NetworkGraphDimension dimension = NetworkGraphDimension.twoD,
    SimpleBarChartStyle style = SimpleBarChartStyle.trendy,
    double height = 400,
    EdgeInsets padding = _defaultPadding,
    bool is3D = false,
    bool autoRotate = false,
    bool showControls = true,
    double minNodeRadius = 14,
    double maxNodeRadius = 32,
    AdvancedNetworkNodeTapCallback? onNodeTap,
    AdvancedNetworkLinkTapCallback? onLinkTap,
    AdvancedNetworkTooltipBuilder? tooltipBuilder,
  }) {
    return AdvancedNetworkGraphChart(
      key: key,
      nodes: members,
      links: connections,
      layout: layout,
      dimension: dimension,
      style: style,
      height: height,
      padding: padding,
      is3D: is3D,
      autoRotate: autoRotate,
      directed: connections.any((c) => !c.isMutual),
      showLinkLabels: false,
      showControls: showControls,
      minNodeRadius: minNodeRadius,
      maxNodeRadius: maxNodeRadius,
      onNodeTap: onNodeTap,
      onLinkTap: onLinkTap,
      tooltipBuilder: tooltipBuilder,
    );
  }

  @override
  State<AdvancedNetworkGraphChart> createState() =>
      _AdvancedNetworkGraphChartState();
}

class _AdvancedNetworkGraphChartState extends State<AdvancedNetworkGraphChart>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _pulseController;
  late final AnimationController _autoRotateController;

  late Animation<double> _introAnimation;
  late Animation<double> _pulseAnimation;

  late bool _is3D;
  late bool _autoRotate;
  double _rotationX = 0.28;
  double _rotationY = 0.35;
  double _scale = 1.0;
  Offset _panOffset = Offset.zero;

  Offset? _lastPointerPos;
  String? _draggedNodeId;
  Offset? _dragStartPointer;

  // Pinch-to-zoom tracking
  bool _isPinching = false;
  double _startPinchScale = 1.0;
  Offset _startPinchFocal = Offset.zero;
  Offset _startPinchOffset = Offset.zero;

  // Selection & hover
  AdvancedNetworkSelection? _selection;
  AdvancedNetworkNode? _hoveredNode;
  Offset _pointerPosition = Offset.zero;

  // Node collapse
  final Set<String> _collapsedNodeIds = {};

  // Spatial positions map: nodeId -> Vector3(x, y, z)
  final Map<String, vmath.Vector3> _spatialPositions = {};

  @override
  void initState() {
    super.initState();
    _is3D = widget.is3D || widget.dimension == NetworkGraphDimension.threeD;
    _autoRotate = widget.autoRotate;

    _introController = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );
    _introAnimation = CurvedAnimation(
      parent: _introController,
      curve: widget.animationCurve,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.18).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.value = 1.0;

    _autoRotateController =
        AnimationController(vsync: this, duration: const Duration(seconds: 22))
          ..addListener(() {
            if (_autoRotate && _is3D) {
              setState(() {
                _rotationY = (_rotationY + 0.008) % (2 * math.pi);
              });
            }
          });

    if (_autoRotate) {
      _autoRotateController.repeat();
    }

    _initializePositions();
    _introController.forward();
  }

  void _checkPulseAnimation() {
    final shouldPulse =
        _selection != null || _hoveredNode != null || _draggedNodeId != null;
    if (shouldPulse && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!shouldPulse && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant AdvancedNetworkGraphChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nodes != widget.nodes ||
        oldWidget.links != widget.links ||
        oldWidget.layout != widget.layout) {
      _initializePositions();
      _introController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _introController.dispose();
    _pulseController.dispose();
    _autoRotateController.dispose();
    super.dispose();
  }

  void _initializePositions() {
    _spatialPositions.clear();
    final nodes = widget.nodes;
    if (nodes.isEmpty) return;

    final baseRadius = 140.0;

    switch (widget.layout) {
      case NetworkGraphLayout.radial:
        for (var i = 0; i < nodes.length; i++) {
          final node = nodes[i];
          if (node.x != null && node.y != null) {
            _spatialPositions[node.id] = vmath.Vector3(
              (node.x! - 0.5) * 2 * baseRadius,
              (node.y! - 0.5) * 2 * baseRadius,
              (node.z ?? 0.0) * baseRadius,
            );
          } else {
            final angle = -math.pi / 2 + (2 * math.pi * i / nodes.length);
            final z = _is3D ? math.sin(angle * 3) * (baseRadius * 0.4) : 0.0;
            _spatialPositions[node.id] = vmath.Vector3(
              math.cos(angle) * baseRadius,
              math.sin(angle) * baseRadius,
              z,
            );
          }
        }
        break;

      case NetworkGraphLayout.sphere:
        for (var i = 0; i < nodes.length; i++) {
          final phi = math.acos(1 - 2 * (i + 0.5) / nodes.length);
          final theta = math.pi * (1 + math.sqrt(5)) * i;
          final x = baseRadius * math.sin(phi) * math.cos(theta);
          final y = baseRadius * math.sin(phi) * math.sin(theta);
          final z = baseRadius * math.cos(phi);
          _spatialPositions[nodes[i].id] = vmath.Vector3(x, y, z);
        }
        break;

      case NetworkGraphLayout.cylinder:
        final layers = math.max(2, (nodes.length / 5).ceil());
        for (var i = 0; i < nodes.length; i++) {
          final layer = i % layers;
          final angle = 2 * math.pi * (i ~/ layers) / (nodes.length / layers);
          final x = baseRadius * math.cos(angle);
          final z = baseRadius * math.sin(angle);
          final y = (layer - (layers - 1) / 2) * (baseRadius * 0.7);
          _spatialPositions[nodes[i].id] = vmath.Vector3(x, y, z);
        }
        break;

      case NetworkGraphLayout.grouped:
        final groups = <String, List<AdvancedNetworkNode>>{};
        for (final n in nodes) {
          groups.putIfAbsent(n.group ?? 'Default', () => []).add(n);
        }
        final groupList = groups.entries.toList();
        for (var gIdx = 0; gIdx < groupList.length; gIdx++) {
          final gAngle = 2 * math.pi * gIdx / groupList.length;
          final gCenter = vmath.Vector3(
            math.cos(gAngle) * baseRadius * 0.75,
            math.sin(gAngle) * baseRadius * 0.75,
            _is3D ? math.sin(gAngle * 2) * (baseRadius * 0.3) : 0.0,
          );
          final gNodes = groupList[gIdx].value;
          final subRadius = math.max(28.0, baseRadius * 0.35);
          for (var i = 0; i < gNodes.length; i++) {
            if (gNodes.length == 1) {
              _spatialPositions[gNodes[i].id] = gCenter;
            } else {
              final subAngle = 2 * math.pi * i / gNodes.length;
              _spatialPositions[gNodes[i].id] = vmath.Vector3(
                gCenter.x + math.cos(subAngle) * subRadius,
                gCenter.y + math.sin(subAngle) * subRadius,
                gCenter.z +
                    (_is3D ? math.cos(subAngle) * (subRadius * 0.5) : 0),
              );
            }
          }
        }
        break;

      case NetworkGraphLayout.positioned:
        for (final node in nodes) {
          final x = (node.x ?? 0.5) - 0.5;
          final y = (node.y ?? 0.5) - 0.5;
          final z = (node.z ?? 0.0);
          _spatialPositions[node.id] = vmath.Vector3(
            x * 2 * baseRadius,
            y * 2 * baseRadius,
            z * baseRadius,
          );
        }
        break;

      case NetworkGraphLayout.forceDirected:
        // Initialize randomly or radially, then simulate
        for (var i = 0; i < nodes.length; i++) {
          final angle = 2 * math.pi * i / nodes.length;
          _spatialPositions[nodes[i].id] = vmath.Vector3(
            math.cos(angle) * (baseRadius * 0.8),
            math.sin(angle) * (baseRadius * 0.8),
            _is3D ? math.sin(angle * 2) * (baseRadius * 0.4) : 0.0,
          );
        }
        _runForceSimulation();
        break;
    }
  }

  void _runForceSimulation() {
    final spatialNodes = <NetworkSpatialNode>[];
    for (final node in widget.nodes) {
      final pos = _spatialPositions[node.id] ?? vmath.Vector3.zero();
      spatialNodes.add(
        NetworkSpatialNode(
          id: node.id,
          x: pos.x,
          y: pos.y,
          z: pos.z,
          isFixed: node.isFixed,
        ),
      );
    }

    final physicsLinks = <NetworkPhysicsLink>[];
    for (final link in widget.links) {
      physicsLinks.add(
        NetworkPhysicsLink(
          sourceId: link.source,
          targetId: link.target,
          weight: link.value > 0 ? math.min(3.0, link.value) : 1.0,
        ),
      );
    }

    final engine = NetworkGraphPhysicsEngine(config: widget.physicsConfig);
    engine.simulate(
      nodes: spatialNodes,
      links: physicsLinks,
      is3D: _is3D,
      pinnedNodeIds: _draggedNodeId != null ? {_draggedNodeId!} : const {},
    );

    for (final sn in spatialNodes) {
      _spatialPositions[sn.id] = sn.toVector3();
    }
    setState(() {});
  }

  void _toggle3D() {
    setState(() {
      _is3D = !_is3D;
      if (_is3D) {
        _rotationX = 0.28;
        _rotationY = 0.35;
      }
    });
  }

  void _toggleAutoRotate() {
    setState(() {
      _autoRotate = !_autoRotate;
      if (_autoRotate) {
        _autoRotateController.repeat();
      } else {
        _autoRotateController.stop();
      }
    });
  }

  void _resetView() {
    setState(() {
      _scale = 1.0;
      _panOffset = Offset.zero;
      _rotationX = 0.28;
      _rotationY = 0.35;
      if (_autoRotate) {
        _autoRotate = false;
        _autoRotateController.stop();
      }
    });
    _introController.forward(from: 0);
  }

  void _toggleCollapseAll() {
    setState(() {
      if (_collapsedNodeIds.isEmpty) {
        _collapsedNodeIds.addAll(widget.nodes.map((n) => n.id));
      } else {
        _collapsedNodeIds.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formatter = widget.valueFormatter ?? _defaultValueFormatter;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 420.0;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : widget.height;
        final size = Size(width, height);

        if (widget.nodes.isEmpty) {
          return ChartApiSurface(
            isEmpty: true,
            width: width,
            height: height,
            emptyBuilder: widget.emptyBuilder,
            emptySemanticLabel: 'Advanced network graph, no data.',
            accessibility: ChartAccessibilityOptions(
              semanticLabel: widget.semanticLabel,
              excludeFromSemantics: widget.excludeFromSemantics,
            ),
            child: const SizedBox.shrink(),
          );
        }

        final visibleNodes = widget.nodes
            .where((n) => !_collapsedNodeIds.contains(n.id))
            .toList();
        final visibleLinks = widget.links
            .where(
              (l) =>
                  !_collapsedNodeIds.contains(l.source) &&
                  !_collapsedNodeIds.contains(l.target),
            )
            .toList();

        final maxNodeVal = visibleNodes
            .map((n) => n.value)
            .fold<double>(0, math.max);

        const projector = NetworkGraph3DProjector();
        final projectedNodes = projector.projectNodes(
          nodes: visibleNodes,
          positions: _spatialPositions,
          is3D: _is3D,
          rotationX: _rotationX,
          rotationY: _rotationY,
          zoom: _scale,
          panOffset: _panOffset,
          canvasSize: size,
          minRadius: widget.minNodeRadius,
          maxRadius: widget.maxNodeRadius,
          maxNodeValue: maxNodeVal,
        );

        final projectedLinks = projector.projectLinks(
          links: visibleLinks,
          projectedNodes: projectedNodes,
          is3D: _is3D,
        );

        final resolvedLabelStyle =
            widget.labelStyle ??
            theme.textTheme.bodySmall?.copyWith(
              color: widget.labelColor ?? colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ) ??
            TextStyle(
              color: widget.labelColor ?? colorScheme.onSurface,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            );

        final resolvedValueStyle =
            widget.valueStyle ??
            theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ) ??
            TextStyle(
              color: colorScheme.onSurface,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            );

        return ChartApiSurface(
          semanticLabel:
              widget.semanticLabel ??
              _buildDefaultSemanticLabel(visibleNodes, visibleLinks),
          accessibility: ChartAccessibilityOptions(
            semanticLabel: widget.semanticLabel,
            excludeFromSemantics: widget.excludeFromSemantics,
          ),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Gesture detection canvas
                Positioned.fill(
                  child: RawGestureDetector(
                    gestures: {
                      ScaleGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            ScaleGestureRecognizer
                          >(() => ScaleGestureRecognizer(), (
                            ScaleGestureRecognizer instance,
                          ) {
                            instance
                              ..onStart = _handlePinchStart
                              ..onUpdate = _handlePinchUpdate
                              ..onEnd = _handlePinchEnd;
                          }),
                    },
                    child: Listener(
                      onPointerDown: (e) =>
                          _handlePointerDown(e.localPosition, projectedNodes),
                      onPointerMove: (e) =>
                          _handlePointerMove(e.localPosition, e.position),
                      onPointerUp: (_) => _handlePointerUp(),
                      onPointerCancel: (_) => _handlePointerUp(),
                      onPointerSignal: (e) {
                        if (e is PointerScrollEvent) {
                          setState(() {
                            final zoomFactor = e.scrollDelta.dy > 0
                                ? 0.92
                                : 1.08;
                            _scale = (_scale * zoomFactor).clamp(0.25, 4.0);
                          });
                        }
                      },
                      child: MouseRegion(
                        onHover: (e) => _handleHover(
                          e.localPosition,
                          projectedNodes,
                          projectedLinks,
                        ),
                        onExit: (_) => setState(() {
                          _hoveredNode = null;
                        }),
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapUp: (details) => _handleTap(
                            details.localPosition,
                            projectedNodes,
                            projectedLinks,
                          ),
                          child: AnimatedBuilder(
                            animation: Listenable.merge([
                              _introAnimation,
                              _pulseAnimation,
                            ]),
                            builder: (context, _) {
                              return CustomPaint(
                                painter: _AdvancedNetworkGraphPainter(
                                  projectedNodes: projectedNodes,
                                  projectedLinks: projectedLinks,
                                  is3D: _is3D,
                                  style: widget.style,
                                  theme: theme,
                                  colorScheme: colorScheme,
                                  nodeColorOverride: widget.nodeColor,
                                  linkColorOverride: widget.linkColor,
                                  activeColorOverride: widget.activeColor,
                                  labelStyle: resolvedLabelStyle,
                                  valueStyle: resolvedValueStyle,
                                  directed: widget.directed,
                                  showLabels: widget.showLabels,
                                  showValues: widget.showValues,
                                  showLinkLabels: widget.showLinkLabels,
                                  showGroupHulls: widget.showGroupHulls,
                                  showActiveItem: widget.showActiveItem,
                                  minLinkWidth: widget.minLinkWidth,
                                  maxLinkWidth: widget.maxLinkWidth,
                                  linkOpacity: widget.linkOpacity,
                                  valueFormatter: formatter,
                                  selection: _selection,
                                  hoveredNodeId: _hoveredNode?.id,
                                  draggedNodeId: _draggedNodeId,
                                  introProgress: _introAnimation.value,
                                  pulseScale: _pulseAnimation.value,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Floating Glassmorphism Controls Toolbar
                if (widget.showControls)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _buildControlsToolbar(colorScheme),
                  ),

                // Floating Drag Indicator
                if (_draggedNodeId != null)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _buildDragBanner(colorScheme),
                  ),

                // Tooltip
                if (widget.showTooltip &&
                    (_selection != null || _hoveredNode != null))
                  _buildFloatingTooltip(context, size, formatter),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- GESTURE HANDLING ---

  void _handlePinchStart(ScaleStartDetails details) {
    if (details.pointerCount >= 2) {
      _isPinching = true;
      _startPinchScale = _scale;
      _startPinchFocal = details.focalPoint;
      _startPinchOffset = _panOffset;
      _draggedNodeId = null;
      _dragStartPointer = null;
      _lastPointerPos = null;
    }
  }

  void _handlePinchUpdate(ScaleUpdateDetails details) {
    if (!_isPinching) return;
    if (details.pointerCount >= 2 && details.scale != 1.0) {
      final newScale = (_startPinchScale * details.scale).clamp(0.25, 4.0);
      final focalGraph =
          (_startPinchFocal - _startPinchOffset) / _startPinchScale;
      setState(() {
        _scale = newScale;
        _panOffset = details.focalPoint - focalGraph * _scale;
      });
    } else if (details.pointerCount >= 2 && details.scale == 1.0) {
      final delta = details.focalPoint - _startPinchFocal;
      setState(() {
        _panOffset = _startPinchOffset + delta;
      });
    }
  }

  void _handlePinchEnd(ScaleEndDetails details) {
    _isPinching = false;
  }

  void _handlePointerDown(
    Offset localPosition,
    List<ProjectedNetworkNode> projectedNodes,
  ) {
    if (_isPinching) return;
    _lastPointerPos = localPosition;

    if (widget.enableDrag) {
      const projector = NetworkGraph3DProjector();
      final hitNode = projector.hitTestNode(
        touchPosition: localPosition,
        projectedNodes: projectedNodes,
      );
      if (hitNode != null) {
        _draggedNodeId = hitNode.node.id;
        _dragStartPointer = localPosition;
        _checkPulseAnimation();
        setState(() {});
        return;
      }
    }
  }

  void _handlePointerMove(Offset localPosition, Offset globalPosition) {
    if (_isPinching) return;

    if (_draggedNodeId != null && _dragStartPointer != null) {
      final delta = localPosition - _dragStartPointer!;
      final currentPos =
          _spatialPositions[_draggedNodeId!] ?? vmath.Vector3.zero();

      // Project screen delta into graph coordinates
      final graphDeltaX = delta.dx / (_scale * 1.2);
      final graphDeltaY = delta.dy / (_scale * 1.2);

      _spatialPositions[_draggedNodeId!] = vmath.Vector3(
        currentPos.x + graphDeltaX,
        currentPos.y + graphDeltaY,
        currentPos.z,
      );
      _dragStartPointer = localPosition;
      setState(() {});
      return;
    }

    if (_lastPointerPos != null) {
      final delta = localPosition - _lastPointerPos!;
      if (_is3D) {
        setState(() {
          _rotationY = (_rotationY + delta.dx * 0.012) % (2 * math.pi);
          _rotationX = (_rotationX + delta.dy * 0.012).clamp(
            -math.pi / 2.2,
            math.pi / 2.2,
          );
        });
      } else {
        setState(() {
          _panOffset += delta;
        });
      }
      _lastPointerPos = localPosition;
    }
  }

  void _handlePointerUp() {
    if (_isPinching) return;
    _draggedNodeId = null;
    _dragStartPointer = null;
    _lastPointerPos = null;
    _checkPulseAnimation();
    setState(() {});
  }

  void _handleHover(
    Offset localPosition,
    List<ProjectedNetworkNode> projectedNodes,
    List<ProjectedNetworkLink> projectedLinks,
  ) {
    if (_draggedNodeId != null || _isPinching) return;
    _pointerPosition = localPosition;

    const projector = NetworkGraph3DProjector();
    final hit = projector.hitTestNode(
      touchPosition: localPosition,
      projectedNodes: projectedNodes,
    );

    if (hit != null) {
      if (_hoveredNode?.id != hit.node.id) {
        setState(() {
          _hoveredNode = hit.node;
        });
        _checkPulseAnimation();
      }
    } else {
      if (_hoveredNode != null) {
        setState(() {
          _hoveredNode = null;
        });
        _checkPulseAnimation();
      }
    }
  }

  void _handleTap(
    Offset localPosition,
    List<ProjectedNetworkNode> projectedNodes,
    List<ProjectedNetworkLink> projectedLinks,
  ) {
    if (_draggedNodeId != null || _isPinching) return;

    const projector = NetworkGraph3DProjector();
    final hitNode = projector.hitTestNode(
      touchPosition: localPosition,
      projectedNodes: projectedNodes,
    );

    if (hitNode != null) {
      final index = widget.nodes.indexOf(hitNode.node);
      final selection = AdvancedNetworkSelection.node(
        node: hitNode.node,
        index: index >= 0 ? index : 0,
        value: hitNode.node.value,
      );
      setState(() {
        _selection = selection;
        _pointerPosition = localPosition;
      });
      _checkPulseAnimation();
      widget.onNodeTap?.call(hitNode.node, selection.index);
      return;
    }

    final hitLink = projector.hitTestLink(
      touchPosition: localPosition,
      projectedLinks: projectedLinks,
    );

    if (hitLink != null) {
      final index = widget.links.indexOf(hitLink.link);
      final selection = AdvancedNetworkSelection.link(
        link: hitLink.link,
        index: index >= 0 ? index : 0,
        value: hitLink.link.value,
      );
      setState(() {
        _selection = selection;
        _pointerPosition = localPosition;
      });
      _checkPulseAnimation();
      widget.onLinkTap?.call(hitLink.link, selection.index);
      return;
    }

    // Tap outside clears selection
    if (_selection != null) {
      setState(() {
        _selection = null;
      });
      _checkPulseAnimation();
    }
  }

  // --- UI WIDGETS ---

  Widget _buildControlsToolbar(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.enable3D) ...[
            _buildToolbarIconButton(
              icon: _is3D ? Icons.view_in_ar : Icons.threed_rotation,
              tooltip: _is3D ? 'Switch to 2D' : 'Switch to 3D',
              active: _is3D,
              colorScheme: colorScheme,
              onPressed: _toggle3D,
            ),
            _buildToolbarIconButton(
              icon: _autoRotate ? Icons.pause : Icons.play_arrow,
              tooltip: _autoRotate ? 'Pause Rotation' : 'Auto Rotate',
              active: _autoRotate,
              colorScheme: colorScheme,
              onPressed: _toggleAutoRotate,
            ),
            _toolbarDivider(colorScheme),
          ],
          _buildToolbarIconButton(
            icon: Icons.auto_fix_high,
            tooltip: 'Force Layout',
            active: false,
            colorScheme: colorScheme,
            onPressed: _runForceSimulation,
          ),
          _buildToolbarIconButton(
            icon: Icons.add,
            tooltip: 'Zoom In',
            active: false,
            colorScheme: colorScheme,
            onPressed: () {
              setState(() {
                _scale = (_scale + 0.2).clamp(0.25, 4.0);
              });
            },
          ),
          _buildToolbarIconButton(
            icon: Icons.remove,
            tooltip: 'Zoom Out',
            active: false,
            colorScheme: colorScheme,
            onPressed: () {
              setState(() {
                _scale = (_scale - 0.2).clamp(0.25, 4.0);
              });
            },
          ),
          _buildToolbarIconButton(
            icon: Icons.refresh,
            tooltip: 'Reset View',
            active: false,
            colorScheme: colorScheme,
            onPressed: _resetView,
          ),
          _toolbarDivider(colorScheme),
          _buildToolbarIconButton(
            icon: _collapsedNodeIds.isEmpty
                ? Icons.unfold_less
                : Icons.unfold_more,
            tooltip: _collapsedNodeIds.isEmpty ? 'Collapse All' : 'Expand All',
            active: _collapsedNodeIds.isNotEmpty,
            colorScheme: colorScheme,
            onPressed: _toggleCollapseAll,
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarIconButton({
    required IconData icon,
    required String tooltip,
    required bool active,
    required ColorScheme colorScheme,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      icon: Icon(
        icon,
        size: 18,
        color: active ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      onPressed: onPressed,
    );
  }

  Widget _toolbarDivider(ColorScheme colorScheme) {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: colorScheme.outlineVariant.withValues(alpha: 0.6),
    );
  }

  Widget _buildDragBanner(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.pan_tool_alt,
            size: 14,
            color: colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 6),
          Text(
            'Repositioning node...',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingTooltip(
    BuildContext context,
    Size canvasSize,
    AdvancedNetworkValueFormatter formatter,
  ) {
    final selection =
        _selection ??
        (_hoveredNode != null
            ? AdvancedNetworkSelection.node(
                node: _hoveredNode,
                index: widget.nodes.indexOf(_hoveredNode!),
                value: _hoveredNode!.value,
              )
            : null);

    if (selection == null) return const SizedBox.shrink();

    final formatted = formatter(selection.value);
    final child =
        widget.tooltipBuilder?.call(context, selection, formatted) ??
        _DefaultAdvancedTooltip(
          selection: selection,
          formattedValue: formatted,
        );

    const tooltipWidth = 196.0;
    const tooltipHeight = 112.0;

    final maxLeft = math.max(8.0, canvasSize.width - tooltipWidth - 8);
    final maxTop = math.max(8.0, canvasSize.height - tooltipHeight - 8);

    final left = (_pointerPosition.dx + 14).clamp(8.0, maxLeft).toDouble();
    final top = (_pointerPosition.dy - tooltipHeight - 8)
        .clamp(8.0, maxTop)
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(child: child),
    );
  }

  static String _defaultValueFormatter(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value.toStringAsFixed(1);
  }

  static String _buildDefaultSemanticLabel(
    List<AdvancedNetworkNode> nodes,
    List<AdvancedNetworkLink> links,
  ) {
    return 'Advanced network graph, ${nodes.length} nodes and ${links.length} links.';
  }
}

// --- ADVANCED NETWORK GRAPH PAINTER ---

class _AdvancedNetworkGraphPainter extends CustomPainter {
  final List<ProjectedNetworkNode> projectedNodes;
  final List<ProjectedNetworkLink> projectedLinks;
  final bool is3D;
  final SimpleBarChartStyle style;
  final ThemeData theme;
  final ColorScheme colorScheme;
  final Color? nodeColorOverride;
  final Color? linkColorOverride;
  final Color? activeColorOverride;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final bool directed;
  final bool showLabels;
  final bool showValues;
  final bool showLinkLabels;
  final bool showGroupHulls;
  final bool showActiveItem;
  final double minLinkWidth;
  final double maxLinkWidth;
  final double linkOpacity;
  final AdvancedNetworkValueFormatter valueFormatter;
  final AdvancedNetworkSelection? selection;
  final String? hoveredNodeId;
  final String? draggedNodeId;
  final double introProgress;
  final double pulseScale;

  const _AdvancedNetworkGraphPainter({
    required this.projectedNodes,
    required this.projectedLinks,
    required this.is3D,
    required this.style,
    required this.theme,
    required this.colorScheme,
    required this.nodeColorOverride,
    required this.linkColorOverride,
    required this.activeColorOverride,
    required this.labelStyle,
    required this.valueStyle,
    required this.directed,
    required this.showLabels,
    required this.showValues,
    required this.showLinkLabels,
    required this.showGroupHulls,
    required this.showActiveItem,
    required this.minLinkWidth,
    required this.maxLinkWidth,
    required this.linkOpacity,
    required this.valueFormatter,
    required this.selection,
    required this.hoveredNodeId,
    required this.draggedNodeId,
    required this.introProgress,
    required this.pulseScale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (projectedNodes.isEmpty) return;

    // In 3D mode, sort links and nodes by depth (furthest to closest)
    final sortedLinks = List<ProjectedNetworkLink>.from(projectedLinks);
    final sortedNodes = List<ProjectedNetworkNode>.from(projectedNodes);

    if (is3D) {
      sortedLinks.sort((a, b) => a.depth.compareTo(b.depth));
      sortedNodes.sort((a, b) => a.z.compareTo(b.z));
    }

    if (showGroupHulls) {
      _drawGroupHulls(canvas);
    }

    _drawLinks(canvas, sortedLinks);
    _drawNodes(canvas, sortedNodes);

    if (showLabels) {
      _drawLabels(canvas, sortedNodes);
    }
  }

  void _drawGroupHulls(Canvas canvas) {
    final byGroup = <String, List<ProjectedNetworkNode>>{};
    for (final node in projectedNodes) {
      final group = node.node.group;
      if (group != null && group.isNotEmpty) {
        byGroup.putIfAbsent(group, () => []).add(node);
      }
    }

    for (final entry in byGroup.entries) {
      if (entry.value.length < 2) continue;

      final center =
          entry.value.fold<Offset>(
            Offset.zero,
            (sum, n) => sum + n.screenOffset,
          ) /
          entry.value.length.toDouble();

      final maxDist = entry.value
          .map((n) => (n.screenOffset - center).distance + n.radius + 14)
          .fold<double>(0, math.max);

      final hullRadius = maxDist * introProgress;
      final groupColor = entry.value.first.node.color ?? colorScheme.primary;

      canvas.drawCircle(
        center,
        hullRadius,
        Paint()
          ..color = groupColor.withValues(alpha: 0.08)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        hullRadius,
        Paint()
          ..color = groupColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  void _drawLinks(Canvas canvas, List<ProjectedNetworkLink> links) {
    final activeId = draggedNodeId ?? hoveredNodeId ?? selection?.node?.id;
    final selectedLink = selection?.link;

    final maxVal = links.fold<double>(1.0, (m, l) => math.max(m, l.link.value));

    for (final proj in links) {
      final link = proj.link;
      final isConnected =
          activeId != null &&
          (proj.source.node.id == activeId || proj.target.node.id == activeId);
      final isSelected = selectedLink == link;

      final valRatio = maxVal <= 0
          ? 0.5
          : (link.value / maxVal).clamp(0.0, 1.0);
      final baseWidth =
          link.strokeWidth ??
          (minLinkWidth + (maxLinkWidth - minLinkWidth) * valRatio);
      final finalWidth = (isSelected || isConnected)
          ? baseWidth + 1.6
          : baseWidth;

      final alpha =
          (showActiveItem && (activeId != null || selectedLink != null))
          ? (isConnected || isSelected ? linkOpacity + 0.35 : 0.12)
          : linkOpacity;

      final color =
          link.color ??
          linkColorOverride ??
          proj.source.node.color ??
          colorScheme.outline;

      final effectiveAlpha = (alpha * proj.opacity * introProgress).clamp(
        0.0,
        1.0,
      );
      final linkColor =
          (isSelected ? (activeColorOverride ?? colorScheme.primary) : color)
              .withValues(alpha: effectiveAlpha);

      final p1 = proj.source.screenOffset;
      final p2 = proj.target.screenOffset;

      final paint = Paint()
        ..color = linkColor
        ..strokeWidth = finalWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;

      final path = Path();
      if (link.curvature == 0) {
        path.moveTo(p1.dx, p1.dy);
        path.lineTo(p2.dx, p2.dy);
      } else {
        final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
        final dx = p2.dx - p1.dx;
        final dy = p2.dy - p1.dy;
        final normal = Offset(-dy, dx);
        final ctrl = mid + normal * link.curvature;
        path.moveTo(p1.dx, p1.dy);
        path.quadraticBezierTo(ctrl.dx, ctrl.dy, p2.dx, p2.dy);
      }

      if (link.style == NetworkLinkStyle.dashed) {
        _drawDashedPath(canvas, path, paint, dashLength: 8, gapLength: 4);
      } else if (link.style == NetworkLinkStyle.dotted) {
        _drawDashedPath(canvas, path, paint, dashLength: 3, gapLength: 3);
      } else {
        canvas.drawPath(path, paint);
      }

      if (directed || link.directed == true) {
        _drawArrow(canvas, p1, p2, proj.target.radius, paint.color);
      }

      if (showLinkLabels) {
        final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
        final text = link.label ?? valueFormatter(link.value);
        _drawPillText(
          canvas,
          text,
          mid,
          valueStyle.copyWith(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
          colorScheme.surface.withValues(alpha: 0.94),
          colorScheme.outlineVariant.withValues(alpha: 0.8),
        );
      }
    }
  }

  void _drawPillText(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style,
    Color bgColor,
    Color borderColor, {
    double maxWidth = 90,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: maxWidth);

    const padH = 6.0;
    const padV = 2.5;
    final pillRect = Rect.fromCenter(
      center: center,
      width: painter.width + padH * 2,
      height: painter.height + padV * 2,
    );
    final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(6));

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = bgColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void _drawArrow(
    Canvas canvas,
    Offset from,
    Offset to,
    double targetRadius,
    Color color,
  ) {
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final target = Offset(
      to.dx - math.cos(angle) * (targetRadius + 3),
      to.dy - math.sin(angle) * (targetRadius + 3),
    );
    const arrowSize = 7.0;
    final p1 = Offset(
      target.dx - math.cos(angle - math.pi / 6) * arrowSize,
      target.dy - math.sin(angle - math.pi / 6) * arrowSize,
    );
    final p2 = Offset(
      target.dx - math.cos(angle + math.pi / 6) * arrowSize,
      target.dy - math.sin(angle + math.pi / 6) * arrowSize,
    );

    canvas.drawPath(
      Path()
        ..moveTo(target.dx, target.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _drawNodes(Canvas canvas, List<ProjectedNetworkNode> nodes) {
    final activeId = draggedNodeId ?? hoveredNodeId ?? selection?.node?.id;

    for (final proj in nodes) {
      final node = proj.node;
      final isActive = activeId == node.id;
      final isDragged = draggedNodeId == node.id;
      final isConnected =
          activeId != null &&
          projectedLinks.any(
            (l) =>
                (l.source.node.id == activeId && l.target.node.id == node.id) ||
                (l.target.node.id == activeId && l.source.node.id == node.id),
          );

      final related = activeId == null || isActive || isConnected;
      final alpha = (showActiveItem && activeId != null)
          ? (related ? 1.0 : 0.28)
          : 1.0;

      final nodeColor = node.color ?? nodeColorOverride ?? colorScheme.primary;
      final currentRadius =
          proj.radius * (isActive ? pulseScale : 1.0) * introProgress;
      final opacity = (proj.opacity * alpha).clamp(0.0, 1.0);

      final center = proj.screenOffset;

      // Pulse Halo for selected or dragged node
      if (showActiveItem && (isActive || isDragged)) {
        canvas.drawCircle(
          center,
          currentRadius + 8 * pulseScale,
          Paint()
            ..color = (activeColorOverride ?? colorScheme.primary).withValues(
              alpha: 0.22 * opacity,
            )
            ..style = PaintingStyle.fill,
        );
      }

      // Depth shadow
      canvas.drawCircle(
        center + const Offset(1.5, 3),
        currentRadius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.16 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      // Render shape
      switch (node.shape) {
        case NetworkNodeShape.circle:
          _drawCircleNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.card:
        case NetworkNodeShape.pill:
          _drawCardNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.star:
          _drawStarNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.diamond:
          _drawDiamondNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.hexagon:
          _drawHexagonNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.square:
          _drawSquareNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.triangle:
          _drawTriangleNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
        case NetworkNodeShape.custom:
          _drawCustomNode(
            canvas,
            center,
            currentRadius,
            nodeColor,
            opacity,
            isActive,
            node,
          );
          break;
      }
    }
  }

  void _drawCircleNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    // Fill with radial gradient
    final gradient = RadialGradient(
      center: const Alignment(-0.25, -0.25),
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: 0.8 * opacity),
      ],
    );

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Border
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = (isActive ? Colors.amber : Colors.white).withValues(
          alpha: 0.85 * opacity,
        )
        ..strokeWidth = isActive ? 2.6 : 1.4
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // SocialNode: initials or icon or value
    if (node is SocialNode && node.initials != null) {
      _drawText(
        canvas,
        node.initials!,
        center - const Offset(14, 7),
        TextStyle(
          color: Colors.white.withValues(alpha: opacity),
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w800,
        ),
        maxWidth: radius * 1.5,
        align: TextAlign.center,
      );
    } else if (node.icon != null && radius >= 10) {
      _drawIcon(
        canvas,
        center,
        node.icon!,
        Colors.white,
        radius * 1.05,
        opacity,
      );
    } else if (showValues && radius >= 12) {
      _drawText(
        canvas,
        valueFormatter(node.value),
        center - const Offset(16, 6),
        valueStyle.copyWith(color: Colors.white.withValues(alpha: opacity)),
        maxWidth: 32,
        align: TextAlign.center,
      );
    }

    // SocialNode badges: Verified checkmark & Status dot
    if (node is SocialNode) {
      if (node.isVerified && radius >= 12) {
        final badgeCenter = Offset(
          center.dx + radius * 0.72,
          center.dy - radius * 0.72,
        );
        canvas.drawCircle(
          badgeCenter,
          5.5,
          Paint()
            ..color = const Color(0xFF0284C7)
            ..style = PaintingStyle.fill,
        );
        _drawIcon(canvas, badgeCenter, Icons.check, Colors.white, 7, opacity);
      }
      if (node.statusColor != null && radius >= 10) {
        final statusCenter = Offset(
          center.dx + radius * 0.72,
          center.dy + radius * 0.72,
        );
        canvas.drawCircle(
          statusCenter,
          4.5,
          Paint()
            ..color = node.statusColor!
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          statusCenter,
          4.5,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }
    }
  }

  void _drawCardNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final width = radius * 2.8;
    final height = radius * 1.7;
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final isPill = node.shape == NetworkNodeShape.pill;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(isPill ? height / 2 : 8),
    );

    // Agent memory importance aura
    if (node is AgentMemoryNode && node.importance > 0.6) {
      final auraPaint = Paint()
        ..color = color.withValues(alpha: 0.25 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawRRect(rrect.inflate(3.5), auraPaint);
    }

    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: 0.75 * opacity),
      ],
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = (isActive ? Colors.amber : Colors.white).withValues(
          alpha: 0.85 * opacity,
        )
        ..strokeWidth = isActive ? 2.4 : 1.2
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    // Memory Category Badge for AgentMemoryNode
    if (node is AgentMemoryNode && radius >= 13) {
      final badgeText = node.memoryType.name.toUpperCase();
      final badgeStyle = TextStyle(
        fontSize: math.max(6.5, radius * 0.32),
        fontWeight: FontWeight.w800,
        color: Colors.white.withValues(alpha: 0.85 * opacity),
        letterSpacing: 0.6,
      );
      _drawText(
        canvas,
        badgeText,
        Offset(rect.left + 8, rect.top + 4),
        badgeStyle,
        maxWidth: width - 16,
      );
    }

    if (node.icon != null) {
      final iconOffset = (node is AgentMemoryNode && radius >= 13)
          ? Offset(center.dx, center.dy + 3)
          : center;
      _drawIcon(
        canvas,
        iconOffset,
        node.icon!,
        Colors.white,
        radius * 0.85,
        opacity,
      );
    }
  }

  void _drawStarNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    const points = 5;
    const angle = 2 * math.pi / points;
    final path = Path();

    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * 0.48;
      final x = center.dx + r * math.cos(i * angle / 2 - math.pi / 2);
      final y = center.dy + r * math.sin(i * angle / 2 - math.pi / 2);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = (isActive ? Colors.amber : Colors.white).withValues(
          alpha: 0.85 * opacity,
        )
        ..strokeWidth = isActive ? 2.4 : 1.4
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    if (node.icon != null && radius >= 10) {
      _drawIcon(
        canvas,
        center,
        node.icon!,
        Colors.white,
        radius * 0.8,
        opacity,
      );
    }
  }

  void _drawDiamondNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius * 1.15)
      ..lineTo(center.dx + radius * 1.15, center.dy)
      ..lineTo(center.dx, center.dy + radius * 1.15)
      ..lineTo(center.dx - radius * 1.15, center.dy)
      ..close();

    _drawPathNode(canvas, center, path, color, opacity, isActive, node, radius);
  }

  void _drawHexagonNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (i * 60 - 30) * math.pi / 180;
      final x = center.dx + radius * 1.05 * math.cos(angle);
      final y = center.dy + radius * 1.05 * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    _drawPathNode(canvas, center, path, color, opacity, isActive, node, radius);
  }

  void _drawSquareNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final side = radius * 1.8;
    final rect = Rect.fromCenter(center: center, width: side, height: side);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius * 0.25));
    final path = Path()..addRRect(rrect);

    _drawPathNode(canvas, center, path, color, opacity, isActive, node, radius);
  }

  void _drawTriangleNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final path = Path();
    final r = radius * 1.25;
    for (var i = 0; i < 3; i++) {
      final angle = (i * 120 - 90) * math.pi / 180;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    _drawPathNode(canvas, center, path, color, opacity, isActive, node, radius);
  }

  void _drawCustomNode(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
  ) {
    final fillPaint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final borderPaint = Paint()
      ..color = (isActive ? Colors.amber : Colors.white).withValues(
        alpha: 0.85 * opacity,
      )
      ..strokeWidth = isActive ? 2.4 : 1.4
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    if (node.customPainter != null) {
      node.customPainter!(
        canvas,
        center,
        radius,
        fillPaint,
        borderPaint,
        opacity,
        isActive,
      );
      return;
    }

    if (node.customPath != null) {
      final path = node.customPath!(center, radius);
      _drawPathNode(
        canvas,
        center,
        path,
        color,
        opacity,
        isActive,
        node,
        radius,
      );
      return;
    }

    // Fallback to circle
    _drawCircleNode(canvas, center, radius, color, opacity, isActive, node);
  }

  void _drawPathNode(
    Canvas canvas,
    Offset center,
    Path path,
    Color color,
    double opacity,
    bool isActive,
    AdvancedNetworkNode node,
    double radius,
  ) {
    final bounds = path.getBounds();
    final gradient = RadialGradient(
      center: const Alignment(-0.2, -0.2),
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: 0.78 * opacity),
      ],
    );

    canvas.drawPath(
      path,
      Paint()
        ..shader = gradient.createShader(bounds)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = (isActive ? Colors.amber : Colors.white).withValues(
          alpha: 0.85 * opacity,
        )
        ..strokeWidth = isActive ? 2.5 : 1.4
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true,
    );

    if (node.icon != null && radius >= 10) {
      _drawIcon(
        canvas,
        center,
        node.icon!,
        Colors.white,
        radius * 0.85,
        opacity,
      );
    } else if (showValues && radius >= 12) {
      _drawText(
        canvas,
        valueFormatter(node.value),
        center - const Offset(16, 6),
        valueStyle.copyWith(color: Colors.white.withValues(alpha: opacity)),
        maxWidth: 32,
        align: TextAlign.center,
      );
    }
  }

  void _drawLabels(Canvas canvas, List<ProjectedNetworkNode> nodes) {
    for (final proj in nodes) {
      final center = proj.screenOffset;
      final label = proj.node.label;
      final labelOffset = Offset(center.dx - 40, center.dy + proj.radius + 4);

      final alpha = (proj.opacity * introProgress).clamp(0.0, 1.0);
      _drawText(
        canvas,
        label,
        labelOffset,
        labelStyle.copyWith(
          color: (labelStyle.color ?? Colors.black).withValues(alpha: alpha),
        ),
        maxWidth: 80,
        align: TextAlign.center,
      );
    }
  }

  void _drawIcon(
    Canvas canvas,
    Offset center,
    IconData icon,
    Color color,
    double size,
    double opacity,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: color.withValues(alpha: opacity),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final len = math.min(dashLength, metric.length - distance);
        final extract = metric.extractPath(distance, distance + len);
        canvas.drawPath(extract, paint);
        distance += dashLength + gapLength;
      }
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    TextStyle style, {
    double? maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _AdvancedNetworkGraphPainter old) {
    return old.projectedNodes != projectedNodes ||
        old.projectedLinks != projectedLinks ||
        old.is3D != is3D ||
        old.selection != selection ||
        old.hoveredNodeId != hoveredNodeId ||
        old.draggedNodeId != draggedNodeId ||
        old.introProgress != introProgress ||
        old.pulseScale != pulseScale;
  }
}

// --- DEFAULT ADVANCED TOOLTIP ---

class _DefaultAdvancedTooltip extends StatelessWidget {
  final AdvancedNetworkSelection selection;
  final String formattedValue;

  const _DefaultAdvancedTooltip({
    required this.selection,
    required this.formattedValue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isNode = selection.type == NetworkSelectionType.node;
    final node = selection.node;
    final link = selection.link;

    final isAgentMemory = node is AgentMemoryNode;
    final isSocialNode = node is SocialNode;
    final isKgLink = link is KnowledgeGraphLink;
    final isSocialLink = link is SocialLink;

    final title =
        node?.label ?? link?.label ?? '${link?.source} -> ${link?.target}';
    final subtitle =
        node?.subtitle ??
        node?.group ??
        (link != null ? '${link.source} to ${link.target}' : null);

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 218,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isAgentMemory) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (node.color ?? colorScheme.primary).withValues(
                    alpha: 0.35,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  node.memoryTypeLabel.toUpperCase(),
                  style: TextStyle(
                    color: colorScheme.onInverseSurface,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 5),
            ],
            Row(
              children: [
                if (isNode && node?.icon != null) ...[
                  Icon(
                    node!.icon,
                    size: 14,
                    color: colorScheme.onInverseSurface,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onInverseSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isSocialNode && node.isVerified) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.verified,
                    size: 13,
                    color: Colors.lightBlueAccent,
                  ),
                ],
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onInverseSurface.withValues(alpha: 0.75),
                  fontSize: 10.5,
                ),
              ),
            ],
            if (isSocialNode && node.handle != null) ...[
              const SizedBox(height: 2),
              Text(
                node.handle!,
                style: const TextStyle(
                  color: Colors.cyanAccent,
                  fontSize: 10.5,
                ),
              ),
            ],
            if (isAgentMemory) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Importance: ${(node.importance * 100).toInt()}%',
                    style: TextStyle(
                      color: colorScheme.onInverseSurface.withValues(
                        alpha: 0.85,
                      ),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (node.recency != null) ...[
                    const Spacer(),
                    Text(
                      node.recency!,
                      style: TextStyle(
                        color: colorScheme.onInverseSurface.withValues(
                          alpha: 0.7,
                        ),
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ],
              ),
              if (node.tags.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Tags: ${node.tags.join(", ")}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorScheme.onInverseSurface.withValues(alpha: 0.7),
                    fontSize: 9.5,
                  ),
                ),
              ],
            ],
            if (isKgLink && link.similarity != null) ...[
              const SizedBox(height: 4),
              Text(
                'Similarity: ${(link.similarity! * 100).toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: Colors.lightGreenAccent,
                  fontSize: 10,
                ),
              ),
            ],
            if (isSocialLink) ...[
              const SizedBox(height: 4),
              Text(
                'Relation: ${link.relationshipType.name}${link.isMutual ? " (Mutual)" : ""}',
                style: const TextStyle(color: Colors.amberAccent, fontSize: 10),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Value: ',
                  style: TextStyle(
                    color: colorScheme.onInverseSurface.withValues(alpha: 0.8),
                    fontSize: 11,
                  ),
                ),
                Text(
                  formattedValue,
                  style: TextStyle(
                    color: colorScheme.onInverseSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
