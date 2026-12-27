import 'package:material_ui/material_ui.dart';
import 'package:tenun_core/core/chart_animation_system.dart';
import 'package:tenun_core/core/chart_data_processor.dart';
import 'package:tenun_core/core/chart_painter_base.dart';
import '../business_ai_ml_json.dart';
import 'roc_curve_config.dart';

class ROCCurveChartWidget extends StatefulWidget {
  final ROCCurveChartConfig config;

  const ROCCurveChartWidget({super.key, required this.config});

  @override
  State<ROCCurveChartWidget> createState() => _ROCCurveChartWidgetState();
}

class _ROCCurveChartWidgetState extends State<ROCCurveChartWidget>
    with SingleTickerProviderStateMixin {
  late final ChartAnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = ChartAnimationController(
      vsync: this,
      preset: ChartAnimationPreset.draw,
    );
    _anim.addListener(() => setState(() {}));
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final processed = ChartDataProcessor.process(config.series);

    return Column(
      children: [
        if (config.title != null)
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              config.title!.text ?? '',
              style: TextStyle(
                fontSize: config.title!.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        Expanded(
          child: CustomPaint(
            size: Size.infinite,
            painter: ROCCurveChartPainter(
              config: config,
              processed: processed.processed,
              progress: _anim.progress,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'False Positive Rate',
            style: TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ),
      ],
    );
  }
}

class ROCCurveChartPainter extends ChartPainterBase {
  final ROCCurveChartConfig config;
  final List<ProcessedSeries> processed;
  final double progress;

  ROCCurveChartPainter({
    required this.config,
    required this.processed,
    required this.progress,
  }) : super(theme: config.theme);

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Setup Viewport
    final viewport = ChartViewport.fromSize(
      size,
      theme.spacing,
      dataMinX: 0,
      dataMaxX: 1.0,
      dataMinY: 0,
      dataMaxY: 1.0,
    );

    // 2. Draw Grid & Axes
    final yTicks = ChartDataProcessor.niceYTicks(0, 1.0, tickCount: 5);
    drawHorizontalGrid(canvas, viewport, yTicks);
    drawYAxisLabels(canvas, viewport, yTicks, (v) => v.toStringAsFixed(1));

    // 3. Draw Chance Line (Diagonal)
    if (config.showChanceLine) {
      final p1 = viewport.toCanvas(0, 0);
      final p2 = viewport.toCanvas(1, 1);
      canvas.drawLine(p1, p2, strokePaint(config.chanceLineColor, 1.0));
    }

    // 4. Draw ROC Curves
    for (final s in processed) {
      final data = s.series.data ?? const <dynamic>[];
      if (data.isEmpty) continue;

      final paint = strokePaint(
        s.series.color ?? Colors.blue,
        s.series.width ?? 2.0,
      );

      final path = Path();
      var hasPoint = false;
      for (int i = 0; i < data.length; i++) {
        // data expected as [FPR, TPR] or just TPR with implicit FPR index
        final point = BusinessAiMlJson.rocPoint(data[i], i, data.length);
        if (point == null) continue;

        final cp = viewport.toCanvas(point.x, point.y * progress);

        if (!hasPoint) {
          path.moveTo(cp.dx, cp.dy);
          hasPoint = true;
        } else {
          path.lineTo(cp.dx, cp.dy);
        }
      }
      if (hasPoint) canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaintChart(covariant ROCCurveChartPainter old) =>
      old.progress != progress || old.config != config;
}
