import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'globe_chart.dart';
import 'globe_raster_image_cache.dart';
import 'globe_raster_renderer.dart';
import 'globe_tile_selection.dart';
import 'globe_tiles.dart';

/// Stateful, progressive raster basemap layer for [GlobeChartWidget].
///
/// Compose this as the background of the globe and put vector/chart overlays
/// in [child]. The [cache] remains application-owned and is never disposed by
/// this widget. Raster images are retained as leases while visible and are
/// released when tiles leave the selected set or the widget is disposed.
///
/// The widget owns request scheduling and stale-result suppression. Providers,
/// credentials, network policy, and persistent cache remain behind
/// [GlobeRasterTileSource].
class GlobeRasterTileLayer extends StatefulWidget {
  const GlobeRasterTileLayer({
    super.key,
    this.camera,
    this.cameraController,
    required this.cache,
    this.child,
    this.maxTiles = 128,
    this.zoomBias = 0,
    this.subdivisions = 16,
    this.maxConcurrentLoads = 8,
    this.fallbackZoom,
    this.backgroundColor = const Color(0xFF071321),
    this.onTileError,
  }) : assert(camera != null || cameraController != null);

  /// Used when no shared [cameraController] is supplied.
  final GlobeCamera? camera;

  /// Pass the same controller to [GlobeChartWidget] to follow live gestures.
  final GlobeCameraController? cameraController;
  final GlobeRasterImageCache cache;
  final Widget? child;
  final int maxTiles;
  final int zoomBias;
  final int subdivisions;
  final int maxConcurrentLoads;
  final int? fallbackZoom;
  final Color backgroundColor;
  final void Function(GlobeTileCoordinate tile, Object error)? onTileError;

  @override
  State<GlobeRasterTileLayer> createState() => _GlobeRasterTileLayerState();
}

class _GlobeRasterTileLayerState extends State<GlobeRasterTileLayer> {
  final Map<GlobeTileCoordinate, GlobeRasterTileLease> _leases = {};
  int _requestGeneration = 0;
  Size? _lastSize;
  GlobeCamera? _lastCamera;
  GlobeRasterImageCache? _lastCache;
  bool _refreshScheduled = false;
  Size? _pendingSize;

  GlobeCamera get _camera => widget.cameraController?.camera ?? widget.camera!;

  @override
  void initState() {
    super.initState();
    widget.cameraController?.addListener(_handleCameraChanged);
  }

  @override
  void didUpdateWidget(covariant GlobeRasterTileLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cameraController, widget.cameraController)) {
      oldWidget.cameraController?.removeListener(_handleCameraChanged);
      widget.cameraController?.addListener(_handleCameraChanged);
    }
    if (!identical(oldWidget.cache, widget.cache)) {
      _releaseAll();
      _lastCache = null;
    }
    final oldCamera = oldWidget.cameraController?.camera ?? oldWidget.camera;
    if ((oldCamera == null || !_sameCamera(oldCamera, _camera)) ||
        !identical(oldWidget.cameraController, widget.cameraController) ||
        oldWidget.maxTiles != widget.maxTiles ||
        oldWidget.zoomBias != widget.zoomBias ||
        oldWidget.fallbackZoom != widget.fallbackZoom ||
        oldWidget.maxConcurrentLoads != widget.maxConcurrentLoads ||
        !identical(oldWidget.cache, widget.cache)) {
      _scheduleRefresh();
    }
  }

  void _handleCameraChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.cameraController?.removeListener(_handleCameraChanged);
    _requestGeneration++;
    _releaseAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (!size.width.isFinite || !size.height.isFinite) {
          return widget.child ?? const SizedBox.shrink();
        }
        if (_lastSize != size ||
            !_sameCamera(_lastCamera, _camera) ||
            !identical(_lastCache, widget.cache)) {
          _scheduleRefresh(size);
        }
        return ColoredBox(
          color: widget.backgroundColor,
          child: CustomPaint(
            painter: _GlobeRasterTilePainter(
              camera: _camera,
              leases: Map.unmodifiable(_leases),
              subdivisions: widget.subdivisions,
            ),
            child: widget.child,
          ),
        );
      },
    );
  }

  void _scheduleRefresh([Size? size]) {
    if (!mounted) return;
    if (size != null) _pendingSize = size;
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    // Invalidate in-flight work immediately; the next post-frame refresh
    // computes the new target set and starts its own generation.
    _requestGeneration++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshScheduled = false;
      if (!mounted) return;
      final currentSize = _pendingSize ?? _lastSize;
      _pendingSize = null;
      if (currentSize == null || currentSize.isEmpty) return;
      _lastSize = currentSize;
      _lastCamera = _camera;
      _lastCache = widget.cache;
      unawaited(_refresh(currentSize));
    });
  }

  Future<void> _refresh(Size size) async {
    final generation = ++_requestGeneration;
    final metadata = widget.cache.repository.source.metadata;
    final selected = GlobeTileSelector.select(
      camera: _camera,
      viewport: size,
      source: metadata,
      maxTiles: widget.maxTiles,
      zoomBias: widget.zoomBias,
    );
    final wanted = selected.tiles.toSet();

    final obsolete = _leases.keys.where((tile) => !wanted.contains(tile)).toList();
    for (final tile in obsolete) {
      _leases.remove(tile)?.release();
    }
    if (obsolete.isNotEmpty && mounted) setState(() {});

    final pending = selected.tiles.where((tile) => !_leases.containsKey(tile)).toList();
    if (pending.isEmpty) return;

    var nextIndex = 0;
    final workerCount = widget.maxConcurrentLoads
        .clamp(1, 32)
        .clamp(1, pending.length)
        .toInt();

    Future<void> worker() async {
      while (true) {
        if (generation != _requestGeneration || !mounted) return;
        final index = nextIndex++;
        if (index >= pending.length) return;
        final tile = pending[index];
        try {
          final lease = await widget.cache.acquire(
            tile,
            minimumFallbackZoom: widget.fallbackZoom,
          );
          if (lease == null) continue;
          if (!mounted ||
              generation != _requestGeneration ||
              !wanted.contains(tile)) {
            lease.release();
            continue;
          }
          final previous = _leases[tile];
          _leases[tile] = lease;
          previous?.release();
          setState(() {});
        } catch (error) {
          if (mounted && generation == _requestGeneration) {
            widget.onTileError?.call(tile, error);
          }
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
  }

  void _releaseAll() {
    for (final lease in _leases.values) {
      lease.release();
    }
    _leases.clear();
  }

  static bool _sameCamera(GlobeCamera? a, GlobeCamera b) =>
      a != null &&
      a.latitude == b.latitude &&
      a.longitude == b.longitude &&
      a.tilt == b.tilt &&
      a.roll == b.roll &&
      a.zoom == b.zoom &&
      a.perspective == b.perspective;
}

class _GlobeRasterTilePainter extends CustomPainter {
  const _GlobeRasterTilePainter({
    required this.camera,
    required this.leases,
    required this.subdivisions,
  });

  final GlobeCamera camera;
  final Map<GlobeTileCoordinate, GlobeRasterTileLease> leases;
  final int subdivisions;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || leases.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * .405;
    final sphereRadius = radius * camera.zoom.clamp(.65, 2.8).toDouble();
    final sphere = Rect.fromCircle(center: center, radius: sphereRadius);

    canvas.save();
    canvas.clipPath(Path()..addOval(sphere));
    for (final entry in leases.entries) {
      GlobeRasterTileCanvasRenderer.paint(
        canvas: canvas,
        tile: entry.key,
        lease: entry.value,
        subdivisions: subdivisions.clamp(1, GlobeRasterTileMeshBuilder.maxSubdivisions).toInt(),
        project: (coordinate) => _project(coordinate, center, radius),
      );
    }
    canvas.restore();
  }

  GlobeProjectedPoint _project(
    GlobeCoordinate coordinate,
    Offset center,
    double radius,
  ) {
    final latitude = coordinate.latitude * math.pi / 180;
    final longitude = coordinate.longitude * math.pi / 180;
    final latitude0 = camera.latitude * math.pi / 180;
    final longitude0 = camera.longitude * math.pi / 180;
    final deltaLongitude = longitude - longitude0;
    final cosLatitude = math.cos(latitude);
    final x = cosLatitude * math.sin(deltaLongitude);
    final y = math.cos(latitude0) * math.sin(latitude) -
        math.sin(latitude0) * cosLatitude * math.cos(deltaLongitude);
    final z = math.sin(latitude0) * math.sin(latitude) +
        math.cos(latitude0) * cosLatitude * math.cos(deltaLongitude);

    final tilt = camera.tilt * math.pi / 180;
    final roll = camera.roll * math.pi / 180;
    final tiltedY = y * math.cos(tilt) - z * math.sin(tilt);
    final tiltedZ = y * math.sin(tilt) + z * math.cos(tilt);
    final rolledX = x * math.cos(roll) - tiltedY * math.sin(roll);
    final rolledY = x * math.sin(roll) + tiltedY * math.cos(roll);
    final perspective = camera.perspective.clamp(0.0, .35).toDouble();
    final depthScale = 1 / (1 - tiltedZ * perspective);
    final projectedRadius = radius * camera.zoom.clamp(.65, 2.8).toDouble() * depthScale;

    return GlobeProjectedPoint(
      position: Offset(
        center.dx + projectedRadius * rolledX,
        center.dy - projectedRadius * rolledY,
      ),
      isVisible: tiltedZ >= 0,
    );
  }

  @override
  bool shouldRepaint(covariant _GlobeRasterTilePainter oldDelegate) =>
      oldDelegate.camera.latitude != camera.latitude ||
      oldDelegate.camera.longitude != camera.longitude ||
      oldDelegate.camera.tilt != camera.tilt ||
      oldDelegate.camera.roll != camera.roll ||
      oldDelegate.camera.zoom != camera.zoom ||
      oldDelegate.camera.perspective != camera.perspective ||
      !identical(oldDelegate.leases, leases) ||
      oldDelegate.subdivisions != subdivisions;
}
