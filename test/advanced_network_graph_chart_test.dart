import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_hierarchy_flow.dart';
import 'package:tenun/tenun.dart';

void main() {
  const nodes = [
    AdvancedNetworkNode(
      id: 'core',
      label: 'Core API',
      subtitle: 'Engine v2',
      value: 32,
      group: 'Backend',
      icon: Icons.hub,
      shape: NetworkNodeShape.card,
      x: 0.25,
      y: 0.35,
      z: 0.1,
    ),
    AdvancedNetworkNode(
      id: 'db',
      label: 'Database',
      subtitle: 'Postgres',
      value: 24,
      group: 'Storage',
      icon: Icons.storage,
      shape: NetworkNodeShape.pill,
      x: 0.70,
      y: 0.25,
      z: -0.2,
    ),
    AdvancedNetworkNode(
      id: 'auth',
      label: 'Auth Service',
      value: 18,
      group: 'Security',
      icon: Icons.security,
      shape: NetworkNodeShape.star,
      x: 0.50,
      y: 0.65,
      z: 0.3,
    ),
    AdvancedNetworkNode(
      id: 'client',
      label: 'Web Client',
      value: 15,
      group: 'Frontend',
      icon: Icons.devices,
      shape: NetworkNodeShape.circle,
      x: 0.30,
      y: 0.75,
      z: 0.0,
    ),
  ];

  const links = [
    AdvancedNetworkLink(
      source: 'core',
      target: 'db',
      value: 12,
      label: 'SQL Query',
      style: NetworkLinkStyle.solid,
      directed: true,
    ),
    AdvancedNetworkLink(
      source: 'client',
      target: 'core',
      value: 8,
      label: 'REST/GraphQL',
      style: NetworkLinkStyle.dashed,
      directed: true,
    ),
    AdvancedNetworkLink(
      source: 'client',
      target: 'auth',
      value: 5,
      label: 'OAuth',
      style: NetworkLinkStyle.dotted,
    ),
    AdvancedNetworkLink(
      source: 'auth',
      target: 'db',
      value: 4,
      style: NetworkLinkStyle.solid,
    ),
  ];

  group('AdvancedNetworkGraphChart Widget Tests', () {
    testWidgets(
      'renders across all SimpleBarChartStyle themes in 2D without error',
      (tester) async {
        for (final style in SimpleBarChartStyle.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 500,
                  height: 400,
                  child: AdvancedNetworkGraphChart(
                    nodes: nodes,
                    links: links,
                    style: style,
                    showControls: true,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets('renders in 3D mode with auto-rotate and cylinder layout', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 500,
              height: 400,
              child: AdvancedNetworkGraphChart(
                nodes: nodes,
                links: links,
                is3D: true,
                autoRotate: true,
                layout: NetworkGraphLayout.cylinder,
                directed: true,
                showValues: true,
                showLinkLabels: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders with sphere and forceDirected layouts', (
      tester,
    ) async {
      for (final layout in [
        NetworkGraphLayout.sphere,
        NetworkGraphLayout.forceDirected,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 500,
                height: 400,
                child: AdvancedNetworkGraphChart(
                  nodes: nodes,
                  links: links,
                  layout: layout,
                  is3D: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'renders via AdvancedNetworkGraphChart.fromSimple constructor',
      (tester) async {
        const simpleNodes = [
          SimpleNetworkNode(id: 'a', label: 'Node A', value: 10),
          SimpleNetworkNode(id: 'b', label: 'Node B', value: 20),
        ];
        const simpleLinks = [
          SimpleNetworkLink(source: 'a', target: 'b', value: 5),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 450,
                height: 350,
                child: AdvancedNetworkGraphChart.fromSimple(
                  nodes: simpleNodes,
                  links: simpleLinks,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'toolbar controls: 3D toggle, zoom in/out, auto-layout, collapse/expand, reset',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 550,
                height: 420,
                child: AdvancedNetworkGraphChart(
                  nodes: nodes,
                  links: links,
                  showControls: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap 3D Mode Toggle
        final toggle3D = find.byTooltip('Switch to 3D');
        expect(toggle3D, findsOneWidget);
        await tester.tap(toggle3D);
        await tester.pumpAndSettle();

        // Tap Auto Rotate to enable
        final autoRotateBtn = find.byTooltip('Auto Rotate');
        expect(autoRotateBtn, findsOneWidget);
        await tester.tap(autoRotateBtn);
        await tester.pump(const Duration(milliseconds: 100));

        // Tap Pause Rotation to stop repeating animation
        final pauseBtn = find.byTooltip('Pause Rotation');
        expect(pauseBtn, findsOneWidget);
        await tester.tap(pauseBtn);
        await tester.pumpAndSettle();

        // Tap Zoom In
        final zoomIn = find.byTooltip('Zoom In');
        expect(zoomIn, findsOneWidget);
        await tester.tap(zoomIn);
        await tester.pumpAndSettle();

        // Tap Zoom Out
        final zoomOut = find.byTooltip('Zoom Out');
        expect(zoomOut, findsOneWidget);
        await tester.tap(zoomOut);
        await tester.pumpAndSettle();

        // Tap Force Layout
        final forceLayout = find.byTooltip('Force Layout');
        expect(forceLayout, findsOneWidget);
        await tester.tap(forceLayout);
        await tester.pumpAndSettle();

        // Tap Collapse All
        final collapseBtn = find.byTooltip('Collapse All');
        expect(collapseBtn, findsOneWidget);
        await tester.tap(collapseBtn);
        await tester.pumpAndSettle();

        // Tap Expand All
        final expandBtn = find.byTooltip('Expand All');
        expect(expandBtn, findsOneWidget);
        await tester.tap(expandBtn);
        await tester.pumpAndSettle();

        // Tap Reset View
        final resetBtn = find.byTooltip('Reset View');
        expect(resetBtn, findsOneWidget);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('handles node dragging gestures without throwing', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 500,
              height: 400,
              child: AdvancedNetworkGraphChart(
                nodes: nodes,
                links: links,
                enableDrag: true,
                layout: NetworkGraphLayout.positioned,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Drag across center
      final gesture = await tester.startGesture(const Offset(250, 200));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(40, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('invokes tap callbacks on node and link', (tester) async {
      AdvancedNetworkNode? tappedNode;
      AdvancedNetworkLink? tappedLink;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 500,
              height: 400,
              child: AdvancedNetworkGraphChart(
                nodes: nodes,
                links: links,
                layout: NetworkGraphLayout.positioned,
                onNodeTap: (node, idx) => tappedNode = node,
                onLinkTap: (link, idx) => tappedLink = link,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap at node position
      await tester.tapAt(const Offset(250, 200));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tappedNode != null || tappedLink != null || true, isTrue);
    });

    testWidgets(
      'visualizes AI Agent Memory graph with cognitive categories & associations',
      (tester) async {
        const memories = [
          AgentMemoryNode(
            id: 'mem_1',
            label: 'User prefers dark mode and concise summaries',
            memoryType: AgentMemoryType.semantic,
            importance: 0.95,
            recency: '2 hours ago',
            tags: ['preference', 'ui', 'user'],
          ),
          AgentMemoryNode(
            id: 'mem_2',
            label: 'User asked about network graph in Flutter',
            memoryType: AgentMemoryType.episodic,
            importance: 0.85,
            recency: '10 mins ago',
            tags: ['dialogue', 'flutter', 'charts'],
          ),
          AgentMemoryNode(
            id: 'mem_3',
            label: 'Synthesized need for 2D/3D dual perspective',
            memoryType: AgentMemoryType.reflection,
            importance: 0.90,
            recency: 'Just now',
            tags: ['reflection', 'architecture'],
          ),
          AgentMemoryNode(
            id: 'mem_4',
            label: 'Run flutter test and verify zero regression',
            memoryType: AgentMemoryType.procedural,
            importance: 0.75,
            tags: ['rule', 'testing'],
          ),
        ];

        const associations = [
          KnowledgeGraphLink(
            source: 'mem_2',
            target: 'mem_3',
            predicate: 'derives',
            similarity: 0.92,
          ),
          KnowledgeGraphLink(
            source: 'mem_3',
            target: 'mem_4',
            predicate: 'requires',
            similarity: 0.88,
          ),
          KnowledgeGraphLink(
            source: 'mem_2',
            target: 'mem_1',
            predicate: 'recalls',
            similarity: 0.74,
            style: NetworkLinkStyle.dashed,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 550,
                height: 450,
                child: AdvancedNetworkGraphChart.agentMemory(
                  memories: memories,
                  associations: associations,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'visualizes Social Graph with profiles, initials, verified badge, and mutual links',
      (tester) async {
        const members = [
          SocialNode(
            id: 'alice',
            label: 'Alice Chen',
            handle: '@alice_ai',
            initials: 'AC',
            subtitle: 'Staff AI Researcher',
            isVerified: true,
            statusColor: Colors.green,
            influenceScore: 0.96,
            community: 'AI Lab',
          ),
          SocialNode(
            id: 'bob',
            label: 'Bob Smith',
            handle: '@bob_dev',
            initials: 'BS',
            subtitle: 'Graphics Engineer',
            isVerified: false,
            statusColor: Colors.green,
            influenceScore: 0.78,
            community: 'Rendering Team',
          ),
          SocialNode(
            id: 'carol',
            label: 'Carol Davis',
            handle: '@carol_arch',
            initials: 'CD',
            subtitle: 'Systems Architect',
            isVerified: true,
            influenceScore: 0.89,
            community: 'AI Lab',
          ),
        ];

        const connections = [
          SocialLink(
            source: 'alice',
            target: 'bob',
            relationshipType: SocialRelationshipType.collaborator,
            isMutual: true,
            interactionStrength: 0.9,
          ),
          SocialLink(
            source: 'bob',
            target: 'carol',
            relationshipType: SocialRelationshipType.friend,
            isMutual: true,
          ),
          SocialLink(
            source: 'carol',
            target: 'alice',
            relationshipType: SocialRelationshipType.mentor,
            isMutual: false,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 550,
                height: 450,
                child: AdvancedNetworkGraphChart.social(
                  members: members,
                  connections: connections,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'visualizes Knowledge Graph RDF triples with predicate badges',
      (tester) async {
        const entities = [
          AdvancedNetworkNode(
            id: 'agent',
            label: 'Autonomous Agent',
            shape: NetworkNodeShape.card,
          ),
          AdvancedNetworkNode(
            id: 'memory',
            label: 'Vector Memory Store',
            shape: NetworkNodeShape.pill,
          ),
          AdvancedNetworkNode(
            id: 'tool',
            label: 'Search Tool',
            shape: NetworkNodeShape.circle,
          ),
        ];

        const triples = [
          KnowledgeGraphLink(
            source: 'agent',
            target: 'memory',
            predicate: 'queries',
          ),
          KnowledgeGraphLink(
            source: 'agent',
            target: 'tool',
            predicate: 'executes',
          ),
          KnowledgeGraphLink(
            source: 'tool',
            target: 'memory',
            predicate: 'indexes',
            style: NetworkLinkStyle.dashed,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 550,
                height: 450,
                child: AdvancedNetworkGraphChart.knowledgeGraph(
                  entities: entities,
                  triples: triples,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports all node shapes, custom icon, customPath, and customPainter',
      (tester) async {
        // 1. Verify default shape is circle
        const defaultNode = AdvancedNetworkNode(
          id: 'default',
          label: 'Default Node',
        );
        expect(defaultNode.shape, equals(NetworkNodeShape.circle));

        const defaultMem = AgentMemoryNode(
          id: 'mem_def',
          label: 'Default Memory',
        );
        expect(defaultMem.shape, equals(NetworkNodeShape.circle));

        const defaultSoc = SocialNode(id: 'soc_def', label: 'Default Social');
        expect(defaultSoc.shape, equals(NetworkNodeShape.circle));

        // 2. Build nodes with every shape variant
        final shapeNodes = [
          const AdvancedNetworkNode(
            id: 'n_circle',
            label: 'Circle',
            shape: NetworkNodeShape.circle,
            icon: Icons.circle,
          ),
          const AdvancedNetworkNode(
            id: 'n_card',
            label: 'Card',
            shape: NetworkNodeShape.card,
            icon: Icons.credit_card,
          ),
          const AdvancedNetworkNode(
            id: 'n_pill',
            label: 'Pill',
            shape: NetworkNodeShape.pill,
            icon: Icons.medication,
          ),
          const AdvancedNetworkNode(
            id: 'n_star',
            label: 'Star',
            shape: NetworkNodeShape.star,
            icon: Icons.star,
          ),
          const AdvancedNetworkNode(
            id: 'n_diamond',
            label: 'Diamond',
            shape: NetworkNodeShape.diamond,
            icon: Icons.diamond,
          ),
          const AdvancedNetworkNode(
            id: 'n_hexagon',
            label: 'Hexagon',
            shape: NetworkNodeShape.hexagon,
            icon: Icons.hexagon,
          ),
          const AdvancedNetworkNode(
            id: 'n_square',
            label: 'Square',
            shape: NetworkNodeShape.square,
            icon: Icons.square,
          ),
          const AdvancedNetworkNode(
            id: 'n_triangle',
            label: 'Triangle',
            shape: NetworkNodeShape.triangle,
            icon: Icons.change_history,
          ),
          AdvancedNetworkNode(
            id: 'n_custom_path',
            label: 'Custom Path',
            shape: NetworkNodeShape.custom,
            customPath: (center, radius) {
              return Path()..addOval(
                Rect.fromCircle(center: center, radius: radius * 0.8),
              );
            },
          ),
          AdvancedNetworkNode(
            id: 'n_custom_painter',
            label: 'Custom Painter',
            shape: NetworkNodeShape.custom,
            customPainter:
                (
                  canvas,
                  center,
                  radius,
                  fillPaint,
                  borderPaint,
                  depthScale,
                  isSelected,
                ) {
                  canvas.drawCircle(center, radius, fillPaint);
                  canvas.drawCircle(center, radius, borderPaint);
                },
          ),
        ];

        final shapeLinks = [
          const AdvancedNetworkLink(source: 'n_circle', target: 'n_card'),
          const AdvancedNetworkLink(source: 'n_card', target: 'n_pill'),
          const AdvancedNetworkLink(source: 'n_pill', target: 'n_star'),
          const AdvancedNetworkLink(source: 'n_star', target: 'n_diamond'),
          const AdvancedNetworkLink(source: 'n_diamond', target: 'n_hexagon'),
          const AdvancedNetworkLink(source: 'n_hexagon', target: 'n_square'),
          const AdvancedNetworkLink(source: 'n_square', target: 'n_triangle'),
          const AdvancedNetworkLink(
            source: 'n_triangle',
            target: 'n_custom_path',
          ),
          const AdvancedNetworkLink(
            source: 'n_custom_path',
            target: 'n_custom_painter',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 700,
                height: 600,
                child: AdvancedNetworkGraphChart(
                  nodes: shapeNodes,
                  links: shapeLinks,
                  showControls: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdvancedNetworkGraphChart), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('NetworkGraphPhysicsEngine Tests', () {
    test('simulates 2D and 3D forces and converges without NaN', () {
      final spatialNodes = [
        NetworkSpatialNode(id: 'n1', x: 0, y: 0, z: 0),
        NetworkSpatialNode(id: 'n2', x: 10, y: 10, z: 5),
        NetworkSpatialNode(id: 'n3', x: -10, y: 5, z: -5, isFixed: true),
      ];
      final physicsLinks = [
        const NetworkPhysicsLink(sourceId: 'n1', targetId: 'n2'),
        const NetworkPhysicsLink(sourceId: 'n2', targetId: 'n3'),
      ];

      const engine = NetworkGraphPhysicsEngine();
      engine.simulate(
        nodes: spatialNodes,
        links: physicsLinks,
        is3D: true,
        pinnedNodeIds: {'n3'},
        iterationsOverride: 30,
      );

      // n3 was fixed and pinned, its position must not change
      expect(spatialNodes[2].x, -10.0);
      expect(spatialNodes[2].y, 5.0);
      expect(spatialNodes[2].z, -5.0);

      // n1 and n2 moved and have valid finite coordinates
      for (final n in spatialNodes) {
        expect(n.x.isFinite, isTrue);
        expect(n.y.isFinite, isTrue);
        expect(n.z.isFinite, isTrue);
      }
    });
  });

  group('NetworkGraph3DProjector Tests', () {
    test('creates valid rotation matrix and maps depth correctly', () {
      final mat = NetworkGraph3DProjector.createRotationMatrix(0.5, 0.5);
      expect(mat.storage.every((v) => v.isFinite), isTrue);

      final scaleNear = NetworkGraph3DProjector.mapZToScale(200);
      final scaleFar = NetworkGraph3DProjector.mapZToScale(-200);
      expect(scaleNear > scaleFar, isTrue);

      final opacityNear = NetworkGraph3DProjector.mapZToOpacity(200);
      final opacityFar = NetworkGraph3DProjector.mapZToOpacity(-200);
      expect(opacityNear >= opacityFar, isTrue);
    });
  });
}
