part of '../pie_chart_variants.dart';

// ─── shared helpers ────────────────────────────────────────────────────────

/// Resolve a color string from a [PieSlice], falling back to theme palette.
Color _sliceColor(PieSlice s, int idx, ChartTheme theme) {
  if (s.color != null) {
    try {
      return colorCache.resolve(s.color!);
    } catch (_) {}
  }
  return theme.palette.colorObjectAt(idx);
}

/// Basic pie/donut slice data.
class PieSlice {
  final String name;
  final double value;
  final String? color;
  const PieSlice({required this.name, required this.value, this.color});
  factory PieSlice.fromJson(Map<String, dynamic> j) => PieSlice(
    name: j['name']?.toString() ?? '',
    value: (j['value'] as num).toDouble(),
    color: j['color']?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'value': value,
    if (color != null) 'color': color,
  };
}

Map<String, dynamic> _pieConfigJson(BaseChartConfig config) => {
  if (config.title != null) 'title': config.title!.toJson(),
  if (config.tooltip != null) 'tooltip': config.tooltip!.toJson(),
  if (config.legend != null) 'legend': config.legend!.toJson(),
  if (config.toolbox != null) 'toolbox': config.toolbox!.toJson(),
  if (config.grid != null) 'grid': config.grid!.toJson(),
};

Map<String, dynamic> _sliceSeries(List<PieSlice> slices, {String? name}) {
  final json = <String, dynamic>{
    'data': slices.map((slice) => slice.toJson()).toList(),
  };
  if (name != null) json['name'] = name;
  return json;
}

/// Draw a wedge arc with optional rounded tips.
Path _wedgePath({
  required Offset center,
  required double innerR,
  required double outerR,
  required double startAngle,
  required double sweepAngle,
  double cornerR = 0,
}) {
  if (sweepAngle.abs() < 0.001) return Path();
  final midStart = startAngle;
  final midEnd = startAngle + sweepAngle;
  final path = Path();
  if (cornerR > 0 && outerR - innerR > cornerR * 2) {
    path.addArc(
      Rect.fromCircle(center: center, radius: outerR),
      midStart,
      sweepAngle,
    );
    path.arcTo(
      Rect.fromCircle(center: center, radius: innerR),
      midEnd,
      -sweepAngle,
      false,
    );
    path.close();
  } else {
    path
      ..moveTo(
        center.dx + innerR * math.cos(midStart),
        center.dy + innerR * math.sin(midStart),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: outerR),
        midStart,
        sweepAngle,
        false,
      )
      ..lineTo(
        center.dx + innerR * math.cos(midEnd),
        center.dy + innerR * math.sin(midEnd),
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: innerR),
        midEnd,
        -sweepAngle,
        false,
      )
      ..close();
  }
  return path;
}

// ═══════════════════════════════════════════════════════════════════════════
// SHARED PIE STATE MIXIN
// ═══════════════════════════════════════════════════════════════════════════

mixin _PieAnimMixin<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  late AnimationController pieCtrl;
  late Animation<double> pieAnim;
  int hovSlice = -1;
  Offset hovPos = Offset.zero;

  void initPieAnim({Duration duration = const Duration(milliseconds: 800)}) {
    pieCtrl = AnimationController(vsync: this, duration: duration);
    pieAnim = CurvedAnimation(parent: pieCtrl, curve: Curves.easeOutBack);
    pieCtrl.addListener(() => setState(() {}));
    pieCtrl.forward();
  }

  void disposePieAnim() => pieCtrl.dispose();
}
