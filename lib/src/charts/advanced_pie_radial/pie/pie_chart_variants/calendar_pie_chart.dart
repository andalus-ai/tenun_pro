part of '../pie_chart_variants.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 7. CALENDAR PIE — mini pies rendered inside a month-grid calendar
// ═══════════════════════════════════════════════════════════════════════════
class CalendarPieDay {
  final int day;
  final List<PieSlice> slices;
  const CalendarPieDay({required this.day, required this.slices});
  factory CalendarPieDay.fromJson(Map<String, dynamic> j) => CalendarPieDay(
    day: (j['day'] as num).toInt(),
    slices: (j['slices'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PieSlice.fromJson)
        .toList(),
  );

  Map<String, dynamic> toJson() => {
    'day': day,
    'slices': slices.map((slice) => slice.toJson()).toList(),
  };
}

class CalendarPieChartConfig extends BaseChartConfig {
  final List<CalendarPieDay> days;
  final int year, month;

  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  CalendarPieChartConfig({
    required this.days,
    this.year = 2024,
    this.month = 1,
    this.theme = ChartTheme.light,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.calendarPie, series: const []);

  @override
  Widget buildChart() => _CalendarPieWidget(config: this);

  factory CalendarPieChartConfig.fromJson(Map<String, dynamic> j) {
    final days = (j['days'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CalendarPieDay.fromJson)
        .toList();
    return CalendarPieChartConfig(
      days: days,
      year: (j['year'] as num?)?.toInt() ?? 2024,
      month: (j['month'] as num?)?.toInt() ?? 1,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    'type': 'calendarPie',
    ..._pieConfigJson(this),
    'year': year,
    'month': month,
    'days': days.map((day) => day.toJson()).toList(),
    'series': [
      {'data': days.map((day) => day.toJson()).toList()},
    ],
  };
}

class _CalendarPieWidget extends StatefulWidget {
  final CalendarPieChartConfig config;
  const _CalendarPieWidget({required this.config});
  @override
  State<_CalendarPieWidget> createState() => _CalPieState();
}

class _CalPieState extends State<_CalendarPieWidget>
    with SingleTickerProviderStateMixin, _PieAnimMixin {
  CalendarPieChartConfig get cfg => widget.config;
  @override
  void initState() {
    super.initState();
    initPieAnim();
  }

  @override
  void dispose() {
    disposePieAnim();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (cfg.title?.text != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Text(
              cfg.title!.text!,
              style: cfg.theme.typography.titleStyle.copyWith(
                color: cfg.theme.titleColor,
              ),
            ),
          ),
        Expanded(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _CalPiePainter(cfg: cfg, progress: pieAnim.value),
            ),
          ),
        ),
      ],
    );
  }
}

class _CalPiePainter extends ChartPainterBase {
  final CalendarPieChartConfig cfg;
  final double progress;
  _CalPiePainter({required this.cfg, required this.progress})
    : super(theme: cfg.theme);
  @override
  bool shouldRepaintChart(covariant _CalPiePainter o) => o.progress != progress;

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 8.0, padT = 32.0, padR = 8.0, padB = 8.0;
    final cellW = (size.width - padL - padR) / 7;
    final rows = 6;
    final cellH = (size.height - padT - padB) / rows;
    final pieR = math.min(cellW, cellH) * 0.38;

    // Day-of-week headers
    const dow = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    for (int d = 0; d < 7; d++) {
      final tp = textPainterCache.get(
        dow[d],
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 9,
        ),
      );
      tp.paint(canvas, Offset(padL + d * cellW + cellW / 2 - tp.width / 2, 10));
    }

    // First day of month (0=Sun)
    final firstDay = DateTime(cfg.year, cfg.month, 1).weekday % 7;
    final daysInMonth = DateTime(cfg.year, cfg.month + 1, 0).day;
    final dayData = {for (final d in cfg.days) d.day: d};

    for (int day = 1; day <= daysInMonth; day++) {
      final slot = day - 1 + firstDay;
      final col = slot % 7;
      final row = slot ~/ 7;
      final cx = padL + col * cellW + cellW / 2;
      final cy = padT + row * cellH + cellH / 2;

      // Cell background
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            padL + col * cellW + 1,
            padT + row * cellH + 1,
            cellW - 2,
            cellH - 2,
          ),
          const Radius.circular(4),
        ),
        Paint()
          ..color = theme.gridColor.withValues(alpha: 0.15)
          ..style = PaintingStyle.fill,
      );

      // Day number
      final tp = textPainterCache.get(
        day.toString(),
        theme.typography.axisLabelStyle.copyWith(
          color: theme.axisLabelColor,
          fontSize: 8,
        ),
      );
      tp.paint(canvas, Offset(padL + col * cellW + 4, padT + row * cellH + 3));

      // Mini pie
      final dd = dayData[day];
      if (dd != null && dd.slices.isNotEmpty) {
        final total = dd.slices.fold(0.0, (a, s) => a + s.value);
        if (total > 0) {
          double start = -math.pi / 2;
          for (int si = 0; si < dd.slices.length; si++) {
            final s = dd.slices[si];
            final sweep = s.value / total * 2 * math.pi * progress;
            final color = _sliceColor(s, si, theme);
            canvas.drawArc(
              Rect.fromCircle(center: Offset(cx, cy + 4), radius: pieR),
              start,
              sweep,
              true,
              Paint()
                ..color = color
                ..style = PaintingStyle.fill
                ..isAntiAlias = true,
            );
            start += sweep;
          }
        }
      } else {
        // Empty circle outline
        canvas.drawCircle(
          Offset(cx, cy + 4),
          pieR * 0.5,
          Paint()
            ..color = theme.gridColor.withValues(alpha: 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }
    }
  }
}
