class CandlestickData {
  const CandlestickData({
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.date,
  });

  final double open;
  final double high;
  final double low;
  final double close;
  final DateTime date;
}
