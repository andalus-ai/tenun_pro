import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_hierarchy_flow.dart' as hierarchy;

void main() {
  Widget host(Widget chart) {
    return MaterialApp(
      home: Scaffold(body: SizedBox(width: 600, height: 380, child: chart)),
    );
  }

  group('hierarchy flow config robustness', () {
    test('funnel and waterfall configs tolerate flexible JSON values', () {
      final funnel = hierarchy.FunnelChartConfig.fromJson({
        'title': 'Pipeline',
        'showLabels': 'yes',
        'showValues': '1',
        'showPercentage': 'true',
        'showConversionRate': '0',
        'neckWidthFraction': '1.4',
        'gapFraction': '-0.5',
        'data': [
          {'label': 'Visits', 'value': '10,000'},
          {'name': 'Leads', 'amount': '6200'},
          {'id': 'Closed', 'y': '420'},
        ],
      });

      expect(funnel.title?.text, 'Pipeline');
      expect(funnel.items.map((item) => item.name), [
        'Visits',
        'Leads',
        'Closed',
      ]);
      expect(funnel.items.first.value, 10000);
      expect(funnel.showPercentage, isTrue);
      expect(funnel.showConversionRate, isFalse);
      expect(funnel.neckWidthFraction, 1);
      expect(funnel.gapFraction, 0);

      final waterfall = hierarchy.WaterfallChartConfig.fromJson({
        'showConnectors': 'no',
        'showRunningTotal': 'yes',
        'barWidthFraction': '2',
        'increaseColor': '#2E7D32',
        'decreaseColor': '#C62828',
        'steps': [
          {'label': 'Opening', 'value': '500', 'isTotal': 'true'},
          {'name': 'Revenue', 'amount': '320'},
          {'name': 'Returns', 'delta': '-80'},
        ],
      });

      expect(waterfall.showConnectors, isFalse);
      expect(waterfall.showRunningTotal, isTrue);
      expect(waterfall.barWidthFraction, 1);
      expect(waterfall.items.first.itemType, hierarchy.WaterfallItemType.total);
      expect(
        waterfall.items.last.itemType,
        hierarchy.WaterfallItemType.decrease,
      );
      expect(waterfall.items.last.value, -80);
    });

    test('gantt and sankey configs tolerate flexible JSON values', () {
      final gantt = hierarchy.GanttChartConfig.fromJson({
        'showDependencies': 'false',
        'showProgress': '1',
        'showToday': '0',
        'rowHeight': '-10',
        'tasks': [
          {
            'id': 1,
            'name': 'Research',
            'start': '2026-01-01',
            'duration': '14',
            'progress': '50',
            'dependencies': 'kickoff',
          },
          {
            'id': 'launch',
            'start': '20260120',
            'milestone': 'yes',
            'progress': '140',
          },
        ],
      });

      expect(gantt.showDependencies, isFalse);
      expect(gantt.showProgress, isTrue);
      expect(gantt.showToday, isFalse);
      expect(gantt.rowHeight, 32);
      expect(gantt.tasks.first.id, '1');
      expect(gantt.tasks.first.deps, ['kickoff']);
      expect(gantt.tasks.first.end, DateTime(2026, 1, 15));
      expect(gantt.tasks.last.isMilestone, isTrue);
      expect(gantt.tasks.last.progress, 100);

      final sankey = hierarchy.SankeyChartConfig.fromJson({
        'showLabels': 'yes',
        'showValues': '1',
        'nodes': [
          {'id': 'source', 'label': 'Source', 'level': '0'},
          {'id': 'target', 'name': 'Target', 'column': '1'},
        ],
        'links': [
          {'from': 'source', 'to': 'target', 'weight': '1,250'},
        ],
      });

      expect(sankey.showLabels, isTrue);
      expect(sankey.showValues, isTrue);
      expect(sankey.nodes.first.name, 'Source');
      expect(sankey.nodes.last.column, 1);
      expect(sankey.links.single.sourceId, 'source');
      expect(sankey.links.single.value, 1250);
    });

    testWidgets('flow charts render flexible payloads', (tester) async {
      final charts = [
        hierarchy.FunnelChartConfig.fromJson({
          'showPercentage': 'true',
          'data': [
            {'label': 'Visits', 'value': '1000'},
            {'label': 'Leads', 'value': '600'},
            {'label': 'Closed', 'value': '120'},
          ],
        }).buildChart(),
        hierarchy.WaterfallChartConfig.fromJson({
          'showConnectors': 'true',
          'data': [
            {'label': 'Opening', 'value': '500', 'isTotal': 'true'},
            {'label': 'Revenue', 'value': '320'},
            {'label': 'Costs', 'value': '-140'},
          ],
        }).buildChart(),
        hierarchy.GanttChartConfig.fromJson({
          'tasks': [
            {
              'id': 'plan',
              'name': 'Plan',
              'start': '2026-01-01',
              'duration': '7',
              'progress': '65',
            },
            {
              'id': 'ship',
              'name': 'Ship',
              'start': '2026-01-10',
              'milestone': 'true',
            },
          ],
        }).buildChart(),
        hierarchy.SankeyChartConfig.fromJson({
          'showValues': 'yes',
          'series': [
            {
              'nodes': [
                {'id': 'a', 'name': 'A', 'column': '0'},
                {'id': 'b', 'name': 'B', 'column': '1'},
              ],
              'links': [
                {'source': 'a', 'target': 'b', 'value': '42'},
              ],
            },
          ],
        }).buildChart(),
      ];

      for (final chart in charts) {
        await tester.pumpWidget(host(chart));
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
