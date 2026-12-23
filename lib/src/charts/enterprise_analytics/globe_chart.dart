import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A geographic coordinate in degrees.
@immutable
class GlobeCoordinate {
  const GlobeCoordinate({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// A reusable point marker rendered on the globe surface.
@immutable
class GlobePoint {
  const GlobePoint({
    required this.id,
    required this.coordinate,
    this.label,
    this.color = const Color(0xFFFFC857),
    this.radius = 3,
  });

  final String id;
  final GlobeCoordinate coordinate;
  final String? label;
  final Color color;
  final double radius;
}

/// A great-circle connection between two geographic coordinates.
@immutable
class GlobeArc {
  const GlobeArc({
    required this.id,
    required this.from,
    required this.to,
    this.color = const Color(0xFF54D6FF),
    this.width = 1.5,
    this.opacity = .85,
  });

  final String id;
  final GlobeCoordinate from;
  final GlobeCoordinate to;
  final Color color;
  final double width;
  final double opacity;
}

/// Projected coordinate exposed to custom layer painters.
@immutable
class GlobeProjectedPoint {
  const GlobeProjectedPoint({required this.position, required this.isVisible});

  final Offset position;
  final bool isVisible;
}

typedef GlobeLayerPainter = void Function(
  Canvas canvas,
  Size size,
  GlobeProjectedPoint Function(GlobeCoordinate coordinate) project,
);

/// User-defined Canvas layer. The callback receives the same orthographic
/// projection used by built-in layers and can be composed at any z-index.
@immutable
class GlobeCustomLayer extends GlobeLayer {
  const GlobeCustomLayer({
    required super.id,
    required this.painter,
    super.visible = true,
    super.opacity = 1,
    super.zIndex = 50,
  });

  final GlobeLayerPainter painter;
}

/// Base contract for independently composable globe layers.
///
/// The renderer sorts layers by [zIndex], then paints visible layers in order.
/// Layer instances are immutable so callers can replace only the changed layer
/// when streaming or refreshing geospatial data.
@immutable
abstract class GlobeLayer {
  const GlobeLayer({
    required this.id,
    this.visible = true,
    this.opacity = 1,
    this.zIndex = 0,
  });

  final String id;
  final bool visible;
  final double opacity;
  final int zIndex;
}

/// Latitude/longitude reference grid.
@immutable
class GlobeGraticuleLayer extends GlobeLayer {
  const GlobeGraticuleLayer({
    super.id = 'graticule',
    super.visible = true,
    super.opacity = .28,
    super.zIndex = 10,
    this.color = const Color(0xFFB9D9E8),
    this.strokeWidth = .55,
    this.latitudeStep = 30,
    this.longitudeStep = 30,
  });

  final Color color;
  final double strokeWidth;
  final int latitudeStep;
  final int longitudeStep;
}

/// Geographic point/marker layer.
@immutable
class GlobePointLayer extends GlobeLayer {
  GlobePointLayer({
    required super.id,
    required List<GlobePoint> points,
    super.visible = true,
    super.opacity = 1,
    super.zIndex = 40,
  }) : points = List.unmodifiable(points);

  final List<GlobePoint> points;
}

/// Great-circle route and network connection layer.
@immutable
class GlobeArcLayer extends GlobeLayer {
  GlobeArcLayer({
    required super.id,
    required List<GlobeArc> arcs,
    super.visible = true,
    super.opacity = 1,
    super.zIndex = 30,
    this.segments = 48,
  }) : arcs = List.unmodifiable(arcs);

  final List<GlobeArc> arcs;
  final int segments;
}

/// Geographic polygon layer. Each ring is a list of coordinates.
@immutable
class GlobePolygon {
  GlobePolygon({
    required this.id,
    required List<GlobeCoordinate> coordinates,
    this.fillColor = const Color(0xFF2E9D82),
    this.strokeColor = const Color(0xFFB8E4D8),
    this.strokeWidth = .7,
  }) : coordinates = List.unmodifiable(coordinates);

  final String id;
  final List<GlobeCoordinate> coordinates;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;
}

/// Polygon and geographic-region layer.
@immutable
class GlobePolygonLayer extends GlobeLayer {
  GlobePolygonLayer({
    required super.id,
    required List<GlobePolygon> polygons,
    super.visible = true,
    super.opacity = .7,
    super.zIndex = 20,
  }) : polygons = List.unmodifiable(polygons);

  final List<GlobePolygon> polygons;
}

/// Camera pose for the globe's 3D projection.
///
/// Latitude/longitude select the geographic point facing the viewer. Tilt and
/// roll rotate the projected sphere around the camera axes. Zoom is clamped
/// by the widget to keep the globe within a useful interactive range.
@immutable
class GlobeCamera {
  const GlobeCamera({
    this.latitude = 15,
    this.longitude = 105,
    this.tilt = 0,
    this.roll = 0,
    this.zoom = 1,
    this.perspective = .12,
  });

  final double latitude;
  final double longitude;
  final double tilt;
  final double roll;
  final double zoom;
  final double perspective;

  GlobeCamera copyWith({
    double? latitude,
    double? longitude,
    double? tilt,
    double? roll,
    double? zoom,
    double? perspective,
  }) => GlobeCamera(
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    tilt: tilt ?? this.tilt,
    roll: roll ?? this.roll,
    zoom: zoom ?? this.zoom,
    perspective: perspective ?? this.perspective,
  );
}

/// Shared camera state for synchronizing the interactive globe and its layers.
///
/// Pass the same controller to [GlobeChartWidget] and [GlobeRasterTileLayer].
/// The controller is application-owned; dispose it when the owning feature is
/// disposed.
class GlobeCameraController extends ChangeNotifier {
  GlobeCameraController([GlobeCamera initialCamera = const GlobeCamera()])
      : _camera = initialCamera;

  GlobeCamera _camera;

  GlobeCamera get camera => _camera;

  void update(GlobeCamera next) {
    if (_sameCamera(_camera, next)) return;
    _camera = next;
    notifyListeners();
  }

  static bool _sameCamera(GlobeCamera a, GlobeCamera b) =>
      a.latitude == b.latitude &&
      a.longitude == b.longitude &&
      a.tilt == b.tilt &&
      a.roll == b.roll &&
      a.zoom == b.zoom &&
      a.perspective == b.perspective;
}

/// Globe presentation and layer composition.
@immutable
class GlobeChartConfig {
  GlobeChartConfig({
    this.backgroundColor = const Color(0xFF071321),
    this.oceanColor = const Color(0xFF102F49),
    this.landColor = const Color(0xFF245B57),
    this.atmosphereColor = const Color(0xFF48B9FF),
    this.initialLatitude = 15,
    this.initialLongitude = 105,
    this.initialTilt = 0,
    this.initialRoll = 0,
    this.initialZoom = 1,
    this.perspective = .12,
    this.lightAlignment = const Alignment(-.28, -.32),
    this.showAtmosphere = true,
    this.showOcean = true,
    this.allowRotation = true,
    this.showBackground = true,
    required List<GlobeLayer> layers,
  }) : layers = List.unmodifiable(
         [...layers]..sort((a, b) => a.zIndex.compareTo(b.zIndex)),
       );

  final Color backgroundColor;
  final Color oceanColor;
  final Color landColor;
  final Color atmosphereColor;
  final double initialLatitude;
  final double initialLongitude;
  final double initialTilt;
  final double initialRoll;
  final double initialZoom;
  final double perspective;
  final Alignment lightAlignment;
  final bool showAtmosphere;
  /// Whether to paint the opaque ocean sphere. Disable when using a raster
  /// basemap behind this widget so vector layers remain transparent.
  final bool showOcean;
  final bool allowRotation;
  final bool showBackground;
  final List<GlobeLayer> layers;
}

/// Interactive perspective-projected 3D Earth globe with composable layers.
///
/// The dependency-light Canvas renderer provides camera rotation, tilt, roll,
/// pinch zoom, horizon clipping, graticules, polygons, points, and great-circle
/// arcs without requiring a map tile service or native 3D runtime.
class GlobeChartWidget extends StatefulWidget {
  const GlobeChartWidget({
    super.key,
    required this.config,
    this.cameraController,
  });

  final GlobeChartConfig config;

  /// Optional shared camera. When supplied, this widget reads and updates it
  /// instead of keeping a private camera state.
  final GlobeCameraController? cameraController;

  @override
  State<GlobeChartWidget> createState() => _GlobeChartWidgetState();
}

class _GlobeChartWidgetState extends State<GlobeChartWidget> {
  late GlobeCamera _camera;
  double _startZoom = 1;
  double _startTilt = 0;
  double _startRoll = 0;

  @override
  void initState() {
    super.initState();
    _camera = widget.cameraController?.camera ?? _initialCamera(widget.config);
    widget.cameraController?.addListener(_handleCameraChanged);
  }

  @override
  void didUpdateWidget(covariant GlobeChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cameraController, widget.cameraController)) {
      oldWidget.cameraController?.removeListener(_handleCameraChanged);
      widget.cameraController?.addListener(_handleCameraChanged);
      _camera = widget.cameraController?.camera ?? _initialCamera(widget.config);
      return;
    }
    if (widget.cameraController == null &&
        (oldWidget.config.initialLatitude != widget.config.initialLatitude ||
         oldWidget.config.initialLongitude != widget.config.initialLongitude ||
         oldWidget.config.initialTilt != widget.config.initialTilt ||
         oldWidget.config.initialRoll != widget.config.initialRoll ||
         oldWidget.config.initialZoom != widget.config.initialZoom ||
         oldWidget.config.perspective != widget.config.perspective)) {
      _camera = _initialCamera(widget.config);
    }
  }

  void _handleCameraChanged() {
    if (!mounted || widget.cameraController == null) return;
    setState(() => _camera = widget.cameraController!.camera);
  }

  @override
  void dispose() {
    widget.cameraController?.removeListener(_handleCameraChanged);
    super.dispose();
  }

  GlobeCamera _initialCamera(GlobeChartConfig config) => GlobeCamera(
    latitude: config.initialLatitude,
    longitude: config.initialLongitude,
    tilt: config.initialTilt,
    roll: config.initialRoll,
    zoom: config.initialZoom,
    perspective: config.perspective,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final painter = _GlobePainter(
          config: widget.config,
          camera: _camera,
          lightAlignment: widget.config.lightAlignment,
        );
        final globe = RepaintBoundary(
          child: CustomPaint(size: size, painter: painter),
        );
        if (!widget.config.allowRotation) return globe;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) {
            _startZoom = _camera.zoom;
            _startTilt = _camera.tilt;
            _startRoll = _camera.roll;
          },
          onScaleUpdate: (details) {
            final next = _camera.copyWith(
              longitude: details.pointerCount > 1
                  ? _camera.longitude
                  : (_camera.longitude - details.focalPointDelta.dx * .3) % 360,
              latitude: details.pointerCount > 1
                  ? _camera.latitude
                  : (_camera.latitude + details.focalPointDelta.dy * .3)
                      .clamp(-89.0, 89.0).toDouble(),
              tilt: details.pointerCount > 1
                  ? (_startTilt + details.focalPointDelta.dy * .35)
                      .clamp(-70.0, 70.0).toDouble()
                  : _camera.tilt,
              roll: details.pointerCount > 1
                  ? _startRoll + details.rotation * 180 / math.pi
                  : _camera.roll,
              zoom: (_startZoom * details.scale).clamp(.65, 2.8).toDouble(),
            );
            if (widget.cameraController != null) {
              widget.cameraController!.update(next);
            } else {
              setState(() => _camera = next);
            }
          },
          child: globe,
        );
      },
    );
  }
}

class _GlobeProjection {
  const _GlobeProjection({
    required this.center,
    required this.radius,
    required this.camera,
  });

  final Offset center;
  final double radius;
  final GlobeCamera camera;

  (Offset, double) project(GlobeCoordinate coordinate) {
    final lat = coordinate.latitude * math.pi / 180;
    final lon = coordinate.longitude * math.pi / 180;
    final lat0 = camera.latitude * math.pi / 180;
    final lon0 = camera.longitude * math.pi / 180;
    final deltaLon = lon - lon0;
    final cosLat = math.cos(lat);
    final x = cosLat * math.sin(deltaLon);
    final y = math.cos(lat0) * math.sin(lat) -
        math.sin(lat0) * cosLat * math.cos(deltaLon);
    final z = math.sin(lat0) * math.sin(lat) +
        math.cos(lat0) * cosLat * math.cos(deltaLon);

    // Rotate the globe around camera X (tilt), then camera Z (roll).
    final tilt = camera.tilt * math.pi / 180;
    final roll = camera.roll * math.pi / 180;
    final tiltedY = y * math.cos(tilt) - z * math.sin(tilt);
    final tiltedZ = y * math.sin(tilt) + z * math.cos(tilt);
    final rolledX = x * math.cos(roll) - tiltedY * math.sin(roll);
    final rolledY = x * math.sin(roll) + tiltedY * math.cos(roll);
    final perspective = camera.perspective.clamp(0.0, .35).toDouble();
    final depthScale = 1 / (1 - tiltedZ * perspective);
    final projectedRadius = radius * camera.zoom.clamp(.65, 2.8).toDouble() * depthScale;
    return (
      Offset(center.dx + projectedRadius * rolledX,
          center.dy - projectedRadius * rolledY),
      tiltedZ,
    );
  }
}

class _GlobePainter extends CustomPainter {
  const _GlobePainter({
    required this.config,
    required this.camera,
    required this.lightAlignment,
  });

  final GlobeChartConfig config;
  final GlobeCamera camera;
  final Alignment lightAlignment;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (config.showBackground) {
      canvas.drawColor(config.backgroundColor, BlendMode.src);
    }

    final radius = math.min(size.width, size.height) * .405;
    final center = Offset(size.width / 2, size.height / 2);
    final projection = _GlobeProjection(
      center: center,
      radius: radius,
      camera: camera,
    );
    final zoomedRadius = radius * camera.zoom.clamp(.65, 2.8).toDouble();
    final sphereRect = Rect.fromCircle(center: center, radius: zoomedRadius);

    if (config.showAtmosphere) {
      final atmosphere = Paint()
        ..shader = RadialGradient(
          colors: [
            config.atmosphereColor.withValues(alpha: .0),
            config.atmosphereColor.withValues(alpha: .0),
            config.atmosphereColor.withValues(alpha: .22),
            config.atmosphereColor.withValues(alpha: .05),
          ],
          stops: const [0, .88, .96, 1],
        ).createShader(
          Rect.fromCircle(center: center, radius: zoomedRadius * 1.12),
        );
      canvas.drawCircle(center, zoomedRadius * 1.12, atmosphere);
    }

    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: lightAlignment,
        radius: 1.05,
        colors: [
          Color.lerp(config.oceanColor, Colors.white, .12)!,
          config.oceanColor,
          const Color(0xFF06111D),
        ],
        stops: const [0, .72, 1],
      ).createShader(sphereRect);
    if (config.showOcean) {
      canvas.drawCircle(center, zoomedRadius, spherePaint);
    }

    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));
    for (final layer in config.layers) {
      if (!layer.visible || layer.opacity <= 0) continue;
      canvas.saveLayer(
        sphereRect,
        Paint()..color = Colors.white.withValues(alpha: layer.opacity.clamp(0.0, 1.0).toDouble()),
      );
      switch (layer) {
        case GlobeGraticuleLayer():
          _paintGraticule(canvas, projection, layer);
        case GlobePolygonLayer():
          _paintPolygons(canvas, projection, layer);
        case GlobeArcLayer():
          _paintArcs(canvas, projection, layer);
        case GlobePointLayer():
          _paintPoints(canvas, projection, layer);
        case GlobeCustomLayer():
          layer.painter(canvas, size, (coordinate) {
            final projected = projection.project(coordinate);
            return GlobeProjectedPoint(
              position: projected.$1,
              isVisible: projected.$2 >= 0,
            );
          });
        default:
          break;
      }
      canvas.restore();
    }
    canvas.restore();

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = config.atmosphereColor.withValues(alpha: .55);
    canvas.drawCircle(center, zoomedRadius, rim);
  }

  void _paintGraticule(
    Canvas canvas,
    _GlobeProjection projection,
    GlobeGraticuleLayer layer,
  ) {
    final paint = Paint()
      ..color = layer.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = layer.strokeWidth;
    for (int latitude = -90; latitude <= 90; latitude += layer.latitudeStep.clamp(1, 90).toInt()) {
      _drawSampledLine(
        canvas,
        projection,
        paint,
        List.generate(
          181,
          (i) => GlobeCoordinate(
            latitude: latitude.toDouble(),
            longitude: -180 + i * 2.0,
          ),
        ),
      );
    }
    for (int longitude = -180;
        longitude < 180;
        longitude += layer.longitudeStep.clamp(1, 180).toInt()) {
      _drawSampledLine(
        canvas,
        projection,
        paint,
        List.generate(
          91,
          (i) => GlobeCoordinate(
            latitude: -90 + i * 2.0,
            longitude: longitude.toDouble(),
          ),
        ),
      );
    }
  }

  void _paintPolygons(
    Canvas canvas,
    _GlobeProjection projection,
    GlobePolygonLayer layer,
  ) {
    for (final polygon in layer.polygons) {
      if (polygon.coordinates.length < 3) continue;
      final points = polygon.coordinates
          .map(projection.project)
          .where((p) => p.$2 >= 0)
          .map((p) => p.$1)
          .toList();
      if (points.length < 3) continue;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = polygon.fillColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = polygon.strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = polygon.strokeWidth,
      );
    }
  }

  void _paintArcs(
    Canvas canvas,
    _GlobeProjection projection,
    GlobeArcLayer layer,
  ) {
    for (final arc in layer.arcs) {
      final coordinates = _greatCircle(
        arc.from,
        arc.to,
        layer.segments.clamp(8, 256).toInt(),
      );
      final paint = Paint()
        ..color = arc.color.withValues(alpha: arc.opacity.clamp(0.0, 1.0).toDouble())
        ..style = PaintingStyle.stroke
        ..strokeWidth = arc.width
        ..strokeCap = StrokeCap.round;
      _drawSampledLine(canvas, projection, paint, coordinates);
    }
  }

  void _paintPoints(
    Canvas canvas,
    _GlobeProjection projection,
    GlobePointLayer layer,
  ) {
    for (final point in layer.points) {
      final projected = projection.project(point.coordinate);
      if (projected.$2 < 0) continue;
      canvas.drawCircle(
        projected.$1,
        point.radius,
        Paint()..color = point.color,
      );
      canvas.drawCircle(
        projected.$1,
        point.radius + 2,
        Paint()
          ..color = point.color.withValues(alpha: .24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      if (point.label != null) {
        final text = TextPainter(
          text: TextSpan(
            text: point.label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w500,
              shadows: [Shadow(color: Colors.black87, blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          projected.$1 + Offset(point.radius + 4, -text.height / 2),
        );
      }
    }
  }

  void _drawSampledLine(
    Canvas canvas,
    _GlobeProjection projection,
    Paint paint,
    List<GlobeCoordinate> coordinates,
  ) {
    final path = Path();
    var drawing = false;
    for (final coordinate in coordinates) {
      final projected = projection.project(coordinate);
      if (projected.$2 < 0) {
        drawing = false;
        continue;
      }
      if (!drawing) {
        path.moveTo(projected.$1.dx, projected.$1.dy);
        drawing = true;
      } else {
        path.lineTo(projected.$1.dx, projected.$1.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  List<GlobeCoordinate> _greatCircle(
    GlobeCoordinate from,
    GlobeCoordinate to,
    int segments,
  ) {
    List<double> vector(GlobeCoordinate c) {
      final lat = c.latitude * math.pi / 180;
      final lon = c.longitude * math.pi / 180;
      return [math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)];
    }

    final a = vector(from);
    final b = vector(to);
    final dot = (a[0] * b[0] + a[1] * b[1] + a[2] * b[2]).clamp(-1.0, 1.0);
    final omega = math.acos(dot);
    final sinOmega = math.sin(omega);
    return List.generate(segments + 1, (i) {
      final t = i / segments;
      final wa = sinOmega.abs() < 1e-8 ? 1 - t : math.sin((1 - t) * omega) / sinOmega;
      final wb = sinOmega.abs() < 1e-8 ? t : math.sin(t * omega) / sinOmega;
      final x = wa * a[0] + wb * b[0];
      final y = wa * a[1] + wb * b[1];
      final z = wa * a[2] + wb * b[2];
      return GlobeCoordinate(
        latitude: math.atan2(z, math.sqrt(x * x + y * y)) * 180 / math.pi,
        longitude: math.atan2(y, x) * 180 / math.pi,
      );
    });
  }

  @override
  bool shouldRepaint(covariant _GlobePainter oldDelegate) =>
      oldDelegate.config != config ||
      oldDelegate.camera.latitude != camera.latitude ||
      oldDelegate.camera.longitude != camera.longitude ||
      oldDelegate.camera.tilt != camera.tilt ||
      oldDelegate.camera.roll != camera.roll ||
      oldDelegate.camera.zoom != camera.zoom ||
      oldDelegate.camera.perspective != camera.perspective ||
      oldDelegate.lightAlignment != lightAlignment;
}
