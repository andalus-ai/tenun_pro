import 'package:tenun_core/core/chart_registry.dart';
import 'package:tenun_core/core/chart_type.dart';

import '../charts/financial/candlestick_ohlc_chart.dart';
import '../charts/financial/trading_charts.dart';

const Set<ChartType> tenunProFinancialTypes = {
  ChartType.candlestick,
  ChartType.ohlc,
  ChartType.kagi,
  ChartType.renko,
  ChartType.macd,
};

final tenunProCandlestickRegistration = ChartRegistration(
  type: ChartType.candlestick,
  typeString: 'candlestick',
  fromJson: CandlestickChartConfig.fromJsonCandlestick,
  description: 'Candlestick / OHLC chart',
  tags: const ['financial', 'trading', 'pro'],
);

final tenunProOhlcRegistration = ChartRegistration(
  type: ChartType.ohlc,
  typeString: 'ohlc',
  fromJson: CandlestickChartConfig.fromJsonOhlc,
  description: 'OHLC chart',
  tags: const ['financial', 'trading', 'pro'],
);

final tenunProKagiRegistration = ChartRegistration(
  type: ChartType.kagi,
  typeString: 'kagi',
  fromJson: KagiChartConfig.fromJson,
  description: 'Kagi trading chart',
  tags: const ['financial', 'trading', 'pro'],
);

final tenunProRenkoRegistration = ChartRegistration(
  type: ChartType.renko,
  typeString: 'renko',
  fromJson: RenkoChartConfig.fromJson,
  description: 'Renko trading chart',
  tags: const ['financial', 'trading', 'pro'],
);

final tenunProMacdRegistration = ChartRegistration(
  type: ChartType.macd,
  typeString: 'macd',
  fromJson: MacdChartConfig.fromJson,
  description: 'MACD trading chart',
  tags: const ['financial', 'trading', 'pro'],
);

final tenunProFinancialChartRegistrations =
    List<ChartRegistration>.unmodifiable([
      tenunProCandlestickRegistration,
      tenunProOhlcRegistration,
      tenunProKagiRegistration,
      tenunProRenkoRegistration,
      tenunProMacdRegistration,
    ]);
