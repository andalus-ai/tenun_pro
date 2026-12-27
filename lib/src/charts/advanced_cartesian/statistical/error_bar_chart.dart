import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/base_config.dart';
import 'package:tenun_core/core/chart_cache.dart';
import 'package:tenun_core/core/chart_data_processor.dart';
import 'package:tenun_core/core/chart_data_signature.dart';
import 'package:tenun_core/core/chart_model.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import 'package:tenun_core/core/chart_theme.dart';
import 'package:tenun_core/core/chart_type.dart';
import 'package:tenun_core/core/grid.dart';
import 'package:tenun_core/core/json_value.dart';
import 'package:tenun_core/core/legend.dart';
import 'package:tenun_core/core/title.dart';
import 'package:tenun_core/core/tooltip.dart';

List<String> _stringValues(Object? raw) =>
    JsonValue.stringList(raw) ?? const <String>[];

class ErrorBarPoint {
  final double mean;
  final double lower; // absolute lower bound
  final double upper; // absolute upper bound
  const ErrorBarPoint({
    required this.mean,
    required this.lower,
    required this.upper,
  });

  factory ErrorBarPoint.fromJson(Map<String, dynamic> j) {
    final mean =
        JsonValue.doubleOrNull(j['mean']) ??
        JsonValue.doubleOrNull(j['value']) ??
        0.0;
    final err = JsonValue.doubleOrNull(j['error']);
    return ErrorBarPoint(
      mean: mean,
      lower: err != null
          ? mean - err
          : JsonValue.doubleOrNull(j['lower']) ?? mean,
      upper: err != null
          ? mean + err
          : JsonValue.doubleOrNull(j['upper']) ?? mean,
    );
  }

  Map<String, dynamic> toJson() => {
    'mean': mean,
    'lower': lower,
    'upper': upper,
  };
}

ErrorBarPoint? _errorBarPointOrNull(Object? item) {
  final json = JsonValue.map(item);
  if (json != null) return ErrorBarPoint.fromJson(json);

  final value = JsonValue.doubleOrNull(item);
  if (value == null) return null;
  return ErrorBarPoint(mean: value, lower: value, upper: value);
}

class ErrorBarChartConfig extends BaseChartConfig {
  final List<String> categories;
  final List<List<ErrorBarPoint>> errorData; // [series][category]
  final bool horizontal;
  final bool showLine; // connect means with a line
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  ErrorBarChartConfig({
    required this.categories,
    required this.errorData,
    this.theme = ChartTheme.light,
    this.horizontal = false,
    this.showLine = true,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.errorBar, series: const []);

  @override
  Widget buildChart() => ErrorBarChartWidget(config: this);

  factory ErrorBarChartConfig.fromJson(Map<String, dynamic> json) {
    final rawS = JsonValue.list(json['series']) ?? const <dynamic>[];
    final errorData = rawS
        .map(JsonValue.map)
        .whereType<Map<String, dynamic>>()
        .map((s) {
          final data = JsonValue.list(s['data']) ?? const <dynamic>[];
          final points = <ErrorBarPoint>[];
          for (final item in data) {
            final point = _errorBarPointOrNull(item);
            if (point != null) points.add(point);
          }
          return points;
        })
        .toList(growable: false);
    return ErrorBarChartConfig(
      categories: _stringValues(json['categories']),
      errorData: errorData,
      horizontal: JsonValue.boolOrNull(json['horizontal']) ?? false,
      showLine: JsonValue.boolOrNull(json['showLine']) ?? true,
      title: json['title'] != null ? TitlesData.fromJson(json['title']) : null,
      tooltip: json['tooltip'] != null
          ? ChartTooltip.fromJson(json['tooltip'])
          : null,
      legend: json['legend'] != null
          ? ChartLegend.fromJson(json['legend'])
          : null,
      toolbox: json['toolbox'] != null
          ? ChartToolbox.fromJson(json['toolbox'])
          : null,
      grid: json['grid'] != null ? GridData.fromJson(json['grid']) : null,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    'categories': categories,
    'series': errorData
        .map(
          (series) => {'data': series.map((point) => point.toJson()).toList()},
        )
        .toList(),
    'horizontal': horizontal,
    'showLine': showLine,
  };
}

class ErrorBarChartWidget extends StatefulWidget {
  final ErrorBarChartConfig config;
  const ErrorBarChartWidget({super.key, required this.config});
  @override
  State<ErrorBarChartWidget> createState() => _ErrorBarState();
}

class _ErrorBarState extends State<ErrorBarChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  late String _dataSignature;
  int _hovCat = -1;
  Offset _hoverPos = Offset.zero;
  ErrorBarChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _ctrl.addListener(() => setState(() {}));
    _dataSignature = ChartDataSignature.fromConfig(widget.config).hash;
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(ErrorBarChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(widget.config).hash;
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _hovCat = -1;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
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
          child: LayoutBuilder(
            builder: (ctx, con) {
              final sz = Size(con.maxWidth, con.maxHeight);
              return Stack(
                children: [
                  MouseRegion(
                    onHover: (e) {
                      final sp = cfg.theme.spacing;
                      final n = cfg.categories.length;
                      if (n == 0) return;
                      final slotW =
                          (sz.width -
                              sp.chartPaddingLeft -
                              sp.chartPaddingRight) /
                          n;
                      setState(() {
                        _hovCat =
                            ((e.localPosition.dx - sp.chartPaddingLeft) / slotW)
                                .floor()
                                .clamp(0, n - 1);
                        _hoverPos = e.localPosition;
                      });
                    },
                    onExit: (_) => setState(() => _hovCat = -1),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _ErrorBarPainter(
                          config: cfg,
                          progress: _anim.value,
                          hovCat: _hovCat,
                          dataSignature: _dataSignature,
                        ),
                      ),
                    ),
                  ),
                  if (_hovCat >= 0) _buildTooltip(sz),
                ],
              );
            },
          ),
        ),
        if (cfg.errorData.length > 1) _buildLegend(),
      ],
    );
  }

  Widget _buildTooltip(Size sz) {
    double x = (_hoverPos.dx + 12).clamp(0, sz.width - 180.0);
    double y = (_hoverPos.dy - 70).clamp(0, sz.height - 100.0);
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: cfg.theme.tooltipBackgroundColor,
            borderRadius: BorderRadius.circular(7),
          ),
          child: DefaultTextStyle(
            style: cfg.theme.typography.tooltipStyle.copyWith(
              color: cfg.theme.tooltipTextColor,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _hovCat < cfg.categories.length
                      ? cfg.categories[_hovCat]
                      : '',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                ...cfg.errorData.asMap().entries.map((e) {
                  if (_hovCat >= e.value.length) return const SizedBox();
                  final p = e.value[_hovCat];
                  return Text(
                    'Mean: ${p.mean.toStringAsFixed(3)}  [${p.lower.toStringAsFixed(3)}, ${p.upper.toStringAsFixed(3)}]',
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 6),
    child: Wrap(
      spacing: 12,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: List.generate(cfg.errorData.length, (i) {
        final color = cfg.theme.palette.colorObjectAt(i);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              'Series ${i + 1}',
              style: cfg.theme.typography.legendStyle.copyWith(
                color: cfg.theme.legendTextColor,
              ),
            ),
          ],
        );
      }),
    ),
  );
}

class _ErrorBarPainter extends ChartPainterBase {
  final ErrorBarChartConfig config;
  final double progress;
  final int hovCat;
  final String dataSignature;

  _ErrorBarPainter({
    required this.config,
    required this.progress,
    required this.hovCat,
    required this.dataSignature,
  }) : super(theme: config.theme);
  @override
  bool shouldRepaintChart(covariant _ErrorBarPainter old) =>
      old.progress != progress ||
      old.hovCat != hovCat ||
      old.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    final n = config.categories.length;
    if (n == 0 || config.errorData.isEmpty) return;
    final sp = theme.spacing;

    double yMin = double.infinity, yMax = double.negativeInfinity;
    for (final s in config.errorData) {
      for (final p in s) {
        if (p.lower < yMin) yMin = p.lower;
        if (p.upper > yMax) yMax = p.upper;
      }
    }
    final pad = (yMax - yMin) * 0.12 + 0.001;
    final vp = ChartViewport(
      left: sp.chartPaddingLeft,
      top: sp.chartPaddingTop,
      right: size.width - sp.chartPaddingRight,
      bottom: size.height - sp.chartPaddingBottom,
      dataMinX: 0,
      dataMaxX: n.toDouble(),
      dataMinY: yMin - pad,
      dataMaxY: yMax + pad,
    );

    final yTicks = ChartDataProcessor.niceYTicks(vp.dataMinY, vp.dataMaxY);
    drawHorizontalGrid(canvas, vp, yTicks);
    drawYAxisLabels(canvas, vp, yTicks, (v) => v.toStringAsFixed(2));

    final slotW = vp.width / n;
    final ns = config.errorData.length;

    for (int si = 0; si < ns; si++) {
      final color = theme.palette.colorObjectAt(si);
      final pts = config.errorData[si];

      // Line connecting means
      if (config.showLine && pts.length > 1) {
        Path? path;
        for (int ci = 0; ci < math.min(n, pts.length); ci++) {
          final cx =
              vp.left + (ci + 0.5) * slotW + (si - (ns - 1) / 2) * slotW * 0.3;
          final cy = vp.toCanvasY(
            pts[ci].mean * progress + vp.dataMinY * (1 - progress),
          );
          if (path == null) {
            path = Path()..moveTo(cx, cy);
          } else {
            path.lineTo(cx, cy);
          }
        }
        if (path != null) {
          canvas.drawPath(
            path,
            paintCache.stroke(color.withValues(alpha: 0.5), 1),
          );
        }
      }

      for (int ci = 0; ci < math.min(n, pts.length); ci++) {
        final p = pts[ci];
        final isHov = ci == hovCat;
        final cx =
            vp.left + (ci + 0.5) * slotW + (si - (ns - 1) / 2) * slotW * 0.3;
        final capW = slotW * 0.12;

        final meanY = vp.toCanvasY(p.mean);
        final loY = vp.toCanvasY(p.lower * progress + p.mean * (1 - progress));
        final hiY = vp.toCanvasY(p.upper * progress + p.mean * (1 - progress));

        // Whisker line
        canvas.drawLine(
          Offset(cx, loY),
          Offset(cx, hiY),
          paintCache.stroke(color, 1.5),
        );
        // Caps
        canvas.drawLine(
          Offset(cx - capW, loY),
          Offset(cx + capW, loY),
          paintCache.stroke(color, 1.5),
        );
        canvas.drawLine(
          Offset(cx - capW, hiY),
          Offset(cx + capW, hiY),
          paintCache.stroke(color, 1.5),
        );
        // Mean dot
        final r = isHov ? 6.0 : 4.5;
        canvas.drawCircle(
          Offset(cx, meanY),
          r,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          Offset(cx, meanY),
          r,
          paintCache.stroke(Colors.white, 1.5),
        );
      }
    }

    drawXAxisLabels(
      canvas,
      vp,
      config.categories,
      List.generate(n, (i) => vp.left + (i + 0.5) * slotW),
    );
    canvas.drawLine(
      Offset(vp.left, vp.bottom),
      Offset(vp.right, vp.bottom),
      axisPaint,
    );
    canvas.drawLine(
      Offset(vp.left, vp.top),
      Offset(vp.left, vp.bottom),
      axisPaint,
    );
  }
}
