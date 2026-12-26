import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_financial.dart' as financial;

void main() {
  Widget host(Widget chart) {
    return MaterialApp(
      home: Scaffold(body: SizedBox(width: 560, height: 360, child: chart)),
    );
  }

  group('financial config robustness', () {
    test('OhlcBar.fromJson tolerates string market rows', () {
      final bar = financial.OhlcBar.fromJson({
        'date': 20260101,
        'open': '100.5',
        'high': '110',
        'low': '98.25',
        'close': '106.75',
        'volume': '1,250',
      });

      expect(bar.date, '20260101');
      expect(bar.open, 100.5);
      expect(bar.high, 110);
      expect(bar.low, 98.25);
      expect(bar.close, 106.75);
      expect(bar.volume, 1250);
    });

    test('candlestick config accepts top-level flexible OHLC data', () {
      final config = financial.CandlestickChartConfig.fromJsonCandlestick({
        'title': 'Market',
        'showVolume': '0',
        'volumePaneFraction': '2',
        'bullColor': '#2E7D32',
        'bearColor': '#C62828',
        'labels': ['Jan 1', 'Jan 2', 'Jan 3'],
        'sampling': {'enabled': 'yes', 'threshold': '2', 'strategy': 'nth'},
        'data': [
          {
            'open': '100',
            'high': '110',
            'low': '96',
            'close': '106',
            'volume': '1,200',
          },
          ['2026-01-02', '106', '112', '101', '108', '1,500'],
          ['109', '115', '104', '111', '1,700'],
        ],
      });

      expect(config.title?.text, 'Market');
      expect(config.showVolume, isFalse);
      expect(config.volumePaneFraction, 0.7);
      expect(config.bars, hasLength(2));
      expect(config.bars.first.date, 'Jan 1');
      expect(config.bars.first.volume, 1200);
    });

    test('OHLC config accepts series data and string options', () {
      final config = financial.CandlestickChartConfig.fromJsonOhlc({
        'showVolume': 'true',
        'volumePaneFraction': '0.25',
        'xAxis': {
          'data': ['D1', 'D2'],
        },
        'series': [
          {
            'name': 'OHLC',
            'data': [
              ['100', '110', '96', '106', '1200'],
              {
                'open': '106',
                'high': '112',
                'low': '101',
                'close': '108',
                'volume': '1500',
              },
            ],
          },
        ],
      });

      expect(config.type, financial.ChartType.ohlc);
      expect(config.showVolume, isTrue);
      expect(config.volumePaneFraction, 0.25);
      expect(config.bars.map((bar) => bar.date), ['D1', 'D2']);
      expect(config.bars.last.close, 108);
    });

    testWidgets('candlestick and OHLC render flexible payloads', (
      tester,
    ) async {
      final charts = [
        financial.CandlestickChartConfig.fromJsonCandlestick({
          'showVolume': 'yes',
          'volumePaneFraction': '0.2',
          'data': [
            ['2026-01-01', '100', '110', '96', '106', '1200'],
            ['2026-01-02', '106', '112', '101', '108', '1500'],
          ],
        }).buildChart(),
        financial.CandlestickChartConfig.fromJsonOhlc({
          'showVolume': '0',
          'series': [
            {
              'data': [
                {
                  'date': '2026-01-01',
                  'open': '100',
                  'high': '110',
                  'low': '96',
                  'close': '106',
                },
                {
                  'date': '2026-01-02',
                  'open': '106',
                  'high': '112',
                  'low': '101',
                  'close': '108',
                },
              ],
            },
          ],
        }).buildChart(),
      ];

      for (final chart in charts) {
        await tester.pumpWidget(host(chart));
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull);
      }
    });
  });
}
