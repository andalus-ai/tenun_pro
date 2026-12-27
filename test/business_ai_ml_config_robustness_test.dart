import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_business_ai_ml.dart' as business;

void main() {
  Widget host(Widget chart) {
    return MaterialApp(
      home: Scaffold(body: SizedBox(width: 520, height: 340, child: chart)),
    );
  }

  group('business and AI/ML config robustness', () {
    test('AI/ML configs tolerate flexible JSON values', () {
      final roc = business.ROCCurveChartConfig.fromJson({
        'title': 'ROC',
        'showChanceLine': '0',
        'chanceLineColor': '#1E88E5',
        'series': [
          {
            'name': 'Model',
            'data': [
              ['0', '0'],
              {'x': '0.2', 'y': '0.74'},
              '1',
            ],
          },
        ],
      });
      expect(roc.title?.text, 'ROC');
      expect(roc.showChanceLine, isFalse);
      expect(roc.series.single.data, hasLength(3));

      final matrix = business.ConfusionMatrixChartConfig.fromJson({
        'classes': [1, 'Approved', 'Escalated'],
        'showPercentages': 'no',
        'baseColor': '#1976D2',
        'data': [
          ['12', '2', '1'],
          ['3', '9'],
          ['0', '4', '11'],
        ],
      });
      expect(matrix.labels, ['1', 'Approved', 'Escalated']);
      expect(matrix.data[1], [3, 9, 0]);
      expect(matrix.showPercentages, isFalse);
    });

    test('business metric configs tolerate flexible JSON values', () {
      final sCurve = business.SCurveChartConfig.fromJson({
        'title': {'text': 2026},
        'autoCumulative': 'yes',
        'targetValue': '1,200',
        'series': [
          {
            'name': 'Planned',
            'data': [
              '100',
              {'value': '200'},
              ['Q3', '300'],
            ],
          },
        ],
      });
      expect(sCurve.title?.text, '2026');
      expect(sCurve.autoCumulative, isTrue);
      expect(sCurve.targetValue, 1200);

      final pareto = business.ParetoChartConfig.fromJson({
        'autoSort': '0',
        'lineIndicatorColor': '#F57C00',
        'xAxis': {
          'data': ['A', 'B', 'C'],
        },
        'series': [
          {
            'name': 'Defects',
            'data': [
              '12',
              {'value': '8'},
              ['C', '3'],
            ],
          },
        ],
      });
      expect(pareto.autoSort, isFalse);
      expect(pareto.xAxis?.data, ['A', 'B', 'C']);

      final indicator = business.IndicatorChartConfig.fromJson({
        'title': {'text': 'Revenue'},
        'value': '42.5',
        'previousValue': {'value': '40'},
        'precision': '2',
        'unit': '%',
      });
      expect(indicator.label, 'Revenue');
      expect(indicator.value, 42.5);
      expect(indicator.previousValue, 40);
      expect(indicator.precision, 2);
      expect(indicator.unit, '%');
    });

    testWidgets('business and AI/ML charts render flexible payloads', (
      tester,
    ) async {
      final charts = [
        business.ROCCurveChartConfig.fromJson({
          'series': [
            {
              'name': 'Model',
              'data': [
                ['0', '0'],
                {'x': '0.4', 'y': '0.82'},
                '1',
              ],
            },
          ],
        }).buildChart(),
        business.ConfusionMatrixChartConfig.fromJson({
          'labels': ['A', 'B'],
          'data': [
            ['8', '2'],
            ['1'],
          ],
        }).buildChart(),
        business.SCurveChartConfig.fromJson({
          'series': [
            {
              'data': [
                '100',
                {'value': '150'},
                ['Q3', '175'],
              ],
            },
          ],
        }).buildChart(),
        business.ParetoChartConfig.fromJson({
          'series': [
            {
              'data': [
                '12',
                {'value': '8'},
                ['C', '3'],
              ],
            },
          ],
        }).buildChart(),
        business.IndicatorChartConfig.fromJson({
          'title': {'text': 'Revenue'},
          'value': '42.5',
          'previousValue': '40',
          'unit': '%',
        }).buildChart(),
      ];

      for (final chart in charts) {
        await tester.pumpWidget(host(chart));
        await tester.pump(const Duration(milliseconds: 1000));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
