part of '../bar.dart';

// ═══════════════════════════════════════════════════════════════════════════
// 2. BAR RACE (animated ranking)
// ═══════════════════════════════════════════════════════════════════════════
/// Animated bar race chart. Provide a list of frames (each frame is a map
/// of label → value); the chart transitions between frames, sorting bars
/// by value each frame with smooth animation.
///
/// JSON:
/// ```json
/// { "type": "barRace", "frameDuration": 1200,
///   "frames": [
///     { "label": "2020", "values": {"China":1440,"India":1380,"USA":330,"Brazil":213} },
///     { "label": "2021", "values": {"China":1444,"India":1393,"USA":333,"Brazil":215} }
///   ] }
/// ```
class BarRaceFrame {
  final String label;
  final Map<String, double> values;
  const BarRaceFrame({required this.label, required this.values});

  factory BarRaceFrame.fromJson(Map<String, dynamic> j) => BarRaceFrame(
    label: j['label']?.toString() ?? '',
    values: (j['values'] as Map? ?? {}).map(
      (k, v) => MapEntry(k.toString(), _readDouble(v)),
    ),
  );

  Map<String, dynamic> toJson() => {'label': label, 'values': values};
}

class BarRaceMarkerStyle {
  final String? text;
  final String? imageAsset;
  final String? imageUrl;
  final double size;
  final String? backgroundColor;
  final String? borderColor;
  final double borderWidth;
  final double borderRadius;
  final double padding;

  const BarRaceMarkerStyle({
    this.text,
    this.imageAsset,
    this.imageUrl,
    this.size = 26,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 0,
    this.borderRadius = 999,
    this.padding = 2,
  });

  factory BarRaceMarkerStyle.fromJson(Object? value) {
    if (value is String) {
      final text = value.trim();
      if (_looksLikeImageUrl(text)) {
        return BarRaceMarkerStyle(imageUrl: text);
      }
      return BarRaceMarkerStyle(text: text);
    }

    if (value is! Map) return const BarRaceMarkerStyle();

    final json = Map<String, dynamic>.from(value);
    final rawImage =
        json['image'] ?? json['src'] ?? json['asset'] ?? json['imageAsset'];
    final imageText = rawImage?.toString();
    final explicitImageUrl = json['imageUrl']?.toString();
    final explicitImageAsset = json['imageAsset']?.toString();
    final imageUrl =
        explicitImageUrl ??
        (imageText != null && _looksLikeImageUrl(imageText) ? imageText : null);
    final imageAsset =
        explicitImageAsset ??
        (imageText != null && !_looksLikeImageUrl(imageText)
            ? imageText
            : null);

    return BarRaceMarkerStyle(
      text: (json['text'] ?? json['icon'] ?? json['fallbackText'])?.toString(),
      imageAsset: imageAsset,
      imageUrl: imageUrl,
      size: _readDouble(json['size'], 26),
      backgroundColor: (json['backgroundColor'] ?? json['background'])
          ?.toString(),
      borderColor: json['borderColor']?.toString(),
      borderWidth: _readDouble(json['borderWidth'], 0),
      borderRadius: _readDouble(json['borderRadius'], 999),
      padding: _readDouble(json['padding'], 2),
    );
  }

  bool get hasImage => imageAsset != null || imageUrl != null;

  Map<String, dynamic> toJson() => {
    'text': text,
    'imageAsset': imageAsset,
    'imageUrl': imageUrl,
    'size': size,
    'backgroundColor': backgroundColor,
    'borderColor': borderColor,
    'borderWidth': borderWidth,
    'borderRadius': borderRadius,
    'padding': padding,
  };

  static bool _looksLikeImageUrl(String value) {
    final normalized = value.toLowerCase();
    return normalized.startsWith('http://') ||
        normalized.startsWith('https://');
  }
}

List<BarRaceFrame> _barRaceFramesFromJson(Map<String, dynamic> json) {
  final rawFrames = json['frames'] as List? ?? const [];
  final categories = (json['categories'] as List? ?? const [])
      .map((e) => e.toString())
      .toList();
  final frameLabels =
      ((json['frameLabels'] as List?) ?? (json['labels'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();

  return rawFrames.asMap().entries.map((entry) {
    final index = entry.key;
    final raw = entry.value;
    final fallbackLabel = index < frameLabels.length
        ? frameLabels[index]
        : (index + 1).toString();

    if (raw is Map) {
      final frameJson = Map<String, dynamic>.from(raw);
      if (frameJson.containsKey('values')) {
        return BarRaceFrame.fromJson({
          ...frameJson,
          'label': frameJson['label'] ?? fallbackLabel,
        });
      }

      final values = <String, double>{};
      frameJson.forEach((key, value) {
        if (key == 'label') return;
        values[key.toString()] = _readDouble(value);
      });
      return BarRaceFrame(
        label: frameJson['label']?.toString() ?? fallbackLabel,
        values: values,
      );
    }

    if (raw is List) {
      return BarRaceFrame(
        label: fallbackLabel,
        values: {
          for (var i = 0; i < math.min(categories.length, raw.length); i++)
            categories[i]: _readDouble(raw[i]),
        },
      );
    }

    return BarRaceFrame(label: fallbackLabel, values: const {});
  }).toList();
}

Map<String, BarRaceMarkerStyle> _barRaceMarkersFromJson(
  Map<String, dynamic> json,
) {
  final markers = <String, BarRaceMarkerStyle>{};

  void merge(Object? value, BarRaceMarkerStyle Function(Object?) parser) {
    if (value is! Map) return;
    value.forEach((key, rawMarker) {
      markers[key.toString()] = parser(rawMarker);
    });
  }

  merge(json['markers'], BarRaceMarkerStyle.fromJson);
  merge(json['icons'], (value) => BarRaceMarkerStyle(text: value?.toString()));
  merge(json['images'], (value) {
    final src = value?.toString();
    if (src == null || src.isEmpty) return const BarRaceMarkerStyle();
    return BarRaceMarkerStyle._looksLikeImageUrl(src)
        ? BarRaceMarkerStyle(imageUrl: src)
        : BarRaceMarkerStyle(imageAsset: src);
  });

  return markers;
}

class BarRaceChartConfig extends BaseChartConfig {
  final List<BarRaceFrame> frames;
  final Map<String, BarRaceMarkerStyle> markers;
  final int frameDuration; // ms per frame
  final bool autoPlay;
  final bool loop;
  final bool showControls;
  final bool showStepControls;
  final bool showProgressIndicator;
  final bool showFrameLabel;
  final int maxBars;
  @override
  // ignore: overridden_fields
  final ChartTheme theme;

  BarRaceChartConfig({
    required this.frames,
    this.markers = const {},
    this.theme = ChartTheme.light,
    this.frameDuration = 1500,
    this.autoPlay = true,
    this.loop = true,
    this.showControls = true,
    this.showStepControls = true,
    this.showProgressIndicator = true,
    this.showFrameLabel = true,
    this.maxBars = 10,
    super.title,
    super.tooltip,
    super.legend,
    super.toolbox,
    super.grid,
  }) : super(type: ChartType.barRace, series: const []);

  @override
  Widget buildChart() => BarRaceChartWidget(config: this);

  factory BarRaceChartConfig.fromJson(Map<String, dynamic> j) {
    final frames = _barRaceFramesFromJson(j);
    return BarRaceChartConfig(
      frames: frames,
      markers: _barRaceMarkersFromJson(j),
      frameDuration: (j['frameDuration'] as num?)?.toInt() ?? 1500,
      autoPlay: j['autoPlay'] as bool? ?? true,
      loop: j['loop'] as bool? ?? true,
      showControls: j['showControls'] as bool? ?? true,
      showStepControls: j['showStepControls'] as bool? ?? true,
      showProgressIndicator: j['showProgressIndicator'] as bool? ?? true,
      showFrameLabel: j['showFrameLabel'] as bool? ?? true,
      maxBars: (j['maxBars'] as num?)?.toInt() ?? 10,
      title: j['title'] != null ? TitlesData.fromJson(j['title']) : null,
      tooltip: j['tooltip'] != null
          ? ChartTooltip.fromJson(j['tooltip'])
          : null,
      legend: j['legend'] != null ? ChartLegend.fromJson(j['legend']) : null,
      toolbox: j['toolbox'] != null
          ? ChartToolbox.fromJson(j['toolbox'])
          : null,
      grid: j['grid'] != null ? GridData.fromJson(j['grid']) : null,
    );
  }
  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    'frames': frames.map((frame) => frame.toJson()).toList(),
    'markers': markers.map((label, marker) => MapEntry(label, marker.toJson())),
    'frameDuration': frameDuration,
    'autoPlay': autoPlay,
    'loop': loop,
    'showControls': showControls,
    'showStepControls': showStepControls,
    'showProgressIndicator': showProgressIndicator,
    'showFrameLabel': showFrameLabel,
    'maxBars': maxBars,
  };
}

class BarRaceChartWidget extends StatefulWidget {
  final BarRaceChartConfig config;

  /// Optional host visibility signal for pausing offscreen autoplay/transition.
  /// The host owns the listenable and must dispose it when no longer needed.
  final ValueListenable<bool>? visibilityListenable;

  const BarRaceChartWidget({
    super.key,
    required this.config,
    this.visibilityListenable,
  });
  @override
  State<BarRaceChartWidget> createState() => _BarRaceState();
}

class _BarRaceState extends State<BarRaceChartWidget>
    with TickerProviderStateMixin {
  AnimationController? _transCtrl;
  Animation<double> _transAnim = const AlwaysStoppedAnimation<double>(1.0);
  AnimationController? _frameTimer;
  bool _motionEnabled = false;
  bool _tickerModeEnabled = true;
  ValueListenable<bool>? _visibilityListenable;
  bool _hostVisible = true;
  int _currentFrame = 0;
  Map<String, double> _toValues = {};
  late _BarRaceRenderData _renderData;
  bool _playing = true;
  late String _dataSignature;
  Map<String, ui.Image> _markerImages = {};
  final Map<String, ImageStream> _markerImageStreams = {};
  final Map<String, ImageStreamListener> _markerImageListeners = {};

  BarRaceChartConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _dataSignature = ChartDataSignature.fromConfig(cfg).hash;
    _resetRaceState();
    _syncVisibilitySubscription();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationPolicy();
    _syncTickerMode();
    _syncMarkerImages();
  }

  @override
  void didUpdateWidget(BarRaceChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignature = ChartDataSignature.fromConfig(cfg).hash;
    if (!identical(oldWidget.visibilityListenable, widget.visibilityListenable)) {
      _syncVisibilitySubscription();
      _syncPlaybackLifecycle();
    }
    if (nextSignature != _dataSignature) {
      _dataSignature = nextSignature;
      _resetRaceState();
      _syncMarkerImages();
      if (_motionEnabled) {
        _transCtrl?.duration = Duration(
          milliseconds: (cfg.frameDuration * 0.8).toInt(),
        );
        _frameTimer?.duration = Duration(milliseconds: cfg.frameDuration);
        if (_lifecycleActive) _transCtrl?.forward(from: 0);
        if (_playing && cfg.frames.length > 1 && _lifecycleActive) {
          _frameTimer?.forward(from: 0);
        } else {
          _frameTimer?.stop();
        }
      }
    }
  }

  void _resetRaceState() {
    _currentFrame = 0;
    _playing = _motionEnabled && cfg.autoPlay;
    final keys = <String>{};
    for (final frame in cfg.frames) {
      keys.addAll(frame.values.keys);
    }
    _renderData = _BarRaceRenderData(keys.toList(growable: false));
    if (cfg.frames.isNotEmpty) {
      _toValues = Map<String, double>.from(cfg.frames[0].values);
      _renderData.setTransition(_toValues, _toValues);
    } else {
      _toValues = {};
      _renderData.setTransition(const {}, const {});
    }
  }

  void _advanceFrame() {
    if (cfg.frames.isEmpty) return;
    if (!cfg.loop && _currentFrame >= cfg.frames.length - 1) {
      setState(() => _playing = false);
      _frameTimer?.stop();
      return;
    }
    final nextFrame = (_currentFrame + 1) % cfg.frames.length;
    _goToFrame(nextFrame, restartTimer: true);
  }

  void _goToFrame(int index, {bool restartTimer = false}) {
    if (cfg.frames.isEmpty) return;
    final nextFrame = cfg.loop
        ? index % cfg.frames.length
        : index.clamp(0, cfg.frames.length - 1);
    final nextValues = cfg.frames[nextFrame].values;
    _renderData.setTransition(_toValues, nextValues);
    _toValues = nextValues;
    setState(() => _currentFrame = nextFrame);
    if (_motionEnabled && _lifecycleActive) {
      _transCtrl?.forward(from: 0);
    } else {
      _transCtrl?.value = 1.0;
    }
    if (_playing && restartTimer && cfg.frames.length > 1) {
      if (_lifecycleActive) {
        _frameTimer?.forward(from: 0);
      } else {
        _frameTimer?.stop(canceled: false);
      }
    }
  }

  void _togglePlaying() {
    if (!_motionEnabled) return;
    setState(() => _playing = !_playing);
    if (_playing && cfg.frames.length > 1 && _lifecycleActive) {
      _frameTimer?.forward();
    } else {
      _frameTimer?.stop();
    }
  }

  void _nextManualFrame() {
    _goToFrame(_currentFrame + 1, restartTimer: _playing);
  }

  void _previousManualFrame() {
    _goToFrame(_currentFrame - 1, restartTimer: _playing);
  }

  void _restartRace() {
    _goToFrame(0, restartTimer: _playing);
  }

  void _syncAnimationPolicy() {
    final requested = ChartAnimationPolicy.resolveForContext(
      context,
      requested: ChartAnimationPreset.grow,
    );
    final shouldAnimate = requested.type != ChartAnimationType.none &&
        requested.duration > Duration.zero;
    if (shouldAnimate == _motionEnabled) return;

    _motionEnabled = shouldAnimate;
    _syncVisibilitySubscription();
    _transCtrl?.dispose();
    _transCtrl = null;
    _frameTimer?.dispose();
    _frameTimer = null;

    if (!shouldAnimate) {
      // Reduced motion displays the final geometry and disables automatic
      // playback. Manual frame navigation remains available and is immediate.
      _transAnim = const AlwaysStoppedAnimation<double>(1.0);
      _playing = false;
      return;
    }

    _transCtrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (cfg.frameDuration * 0.8).toInt()),
    );
    _transAnim = CurvedAnimation(parent: _transCtrl!, curve: Curves.easeInOut);
    _frameTimer = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: cfg.frameDuration),
    );
    _frameTimer!.addStatusListener((status) {
      if (status == AnimationStatus.completed && _playing) _advanceFrame();
    });
    _playing = cfg.autoPlay;
    if (_playing && cfg.frames.length > 1 && _lifecycleActive) {
      _frameTimer!.forward();
    }
  }

  bool get _lifecycleActive =>
      _motionEnabled && _tickerModeEnabled && _hostVisible;

  void _syncVisibilitySubscription() {
    final next = _motionEnabled ? widget.visibilityListenable : null;
    if (identical(next, _visibilityListenable)) {
      _hostVisible = next?.value ?? true;
      return;
    }
    _visibilityListenable?.removeListener(_handleVisibilityChanged);
    _visibilityListenable = next;
    _hostVisible = next?.value ?? true;
    _visibilityListenable?.addListener(_handleVisibilityChanged);
  }

  void _handleVisibilityChanged() {
    _hostVisible = _visibilityListenable?.value ?? true;
    _syncPlaybackLifecycle();
  }

  void _syncPlaybackLifecycle() {
    if (!_motionEnabled) return;
    if (!_lifecycleActive) {
      _transCtrl?.stop(canceled: false);
      _frameTimer?.stop(canceled: false);
      return;
    }
    if (_transCtrl != null && _transCtrl!.value < 1.0) {
      _transCtrl!.forward();
    }
    if (_playing && cfg.frames.length > 1) {
      if ((_frameTimer?.value ?? 1.0) >= 1.0) {
        _frameTimer?.forward(from: 0);
      } else {
        _frameTimer?.forward();
      }
    }
  }

  void _syncTickerMode() {
    final enabled = TickerMode.of(context);
    if (enabled == _tickerModeEnabled) return;
    _tickerModeEnabled = enabled;
    // TickerMode and host visibility are independent gates. Neither may
    // resume the chart while the other remains inactive.
    _syncPlaybackLifecycle();
  }

  void _syncMarkerImages() {
    _releaseMarkerImageListeners();
    _markerImages = {};

    if (cfg.markers.isEmpty) return;

    final imageConfiguration = createLocalImageConfiguration(context);
    for (final entry in cfg.markers.entries) {
      final marker = entry.value;
      if (!marker.hasImage) continue;

      final ImageProvider provider = marker.imageAsset != null
          ? AssetImage(marker.imageAsset!)
          : NetworkImage(marker.imageUrl!);
      final stream = provider.resolve(imageConfiguration);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (imageInfo, synchronousCall) {
          if (!mounted) return;
          if (synchronousCall) {
            _markerImages = {..._markerImages, entry.key: imageInfo.image};
          } else {
            setState(() {
              _markerImages = {..._markerImages, entry.key: imageInfo.image};
            });
          }
        },
        onError: (Object error, StackTrace? stackTrace) {
          // Marker images are decorative; fall back to text/initial markers.
        },
      );
      stream.addListener(listener);
      _markerImageStreams[entry.key] = stream;
      _markerImageListeners[entry.key] = listener;
    }
  }

  void _releaseMarkerImageListeners() {
    for (final entry in _markerImageStreams.entries) {
      final listener = _markerImageListeners[entry.key];
      if (listener != null) {
        entry.value.removeListener(listener);
      }
    }
    _markerImageStreams.clear();
    _markerImageListeners.clear();
  }

  @override
  void dispose() {
    _visibilityListenable?.removeListener(_handleVisibilityChanged);
    _visibilityListenable = null;
    _releaseMarkerImageListeners();
    _transCtrl?.dispose();
    _frameTimer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frameLabel = cfg.frames.isNotEmpty
        ? cfg.frames[_currentFrame].label
        : '';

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
              painter: _BarRacePainter(
                cfg: cfg,
                renderData: _renderData,
                animation: _transAnim,
                frameLabel: frameLabel,
                markerImages: _markerImages,
                dataSignature: _dataSignature,
              ),
            ),
          ),
        ),
        if (cfg.showControls) _buildControls(frameLabel),
      ],
    );
  }

  Widget _buildControls(String frameLabel) {
    final frameCount = cfg.frames.length;
    final textStyle = cfg.theme.typography.axisLabelStyle.copyWith(
      color: cfg.theme.axisLabelColor,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (cfg.showProgressIndicator && frameCount > 1)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 3,
                value: (_currentFrame + 1) / frameCount,
                color: cfg.theme.palette.colorObjectAt(0),
                backgroundColor: cfg.theme.gridColor.withValues(alpha: 0.3),
              ),
            ),
          Row(
            children: [
              IconButton(
                tooltip: _playing ? 'Pause race' : 'Play race',
                visualDensity: VisualDensity.compact,
                onPressed: _motionEnabled ? _togglePlaying : null,
                icon: Icon(
                  _playing ? Icons.pause_circle : Icons.play_circle,
                  size: 28,
                  color: cfg.theme.titleColor,
                ),
              ),
              if (cfg.showStepControls) ...[
                IconButton(
                  tooltip: 'Previous frame',
                  visualDensity: VisualDensity.compact,
                  onPressed: frameCount > 1 ? _previousManualFrame : null,
                  icon: Icon(
                    Icons.skip_previous,
                    color: cfg.theme.axisLabelColor,
                  ),
                ),
                IconButton(
                  tooltip: 'Restart race',
                  visualDensity: VisualDensity.compact,
                  onPressed: frameCount > 1 ? _restartRace : null,
                  icon: Icon(Icons.replay, color: cfg.theme.axisLabelColor),
                ),
                IconButton(
                  tooltip: 'Next frame',
                  visualDensity: VisualDensity.compact,
                  onPressed: frameCount > 1 ? _nextManualFrame : null,
                  icon: Icon(Icons.skip_next, color: cfg.theme.axisLabelColor),
                ),
              ],
              if (cfg.showFrameLabel)
                Expanded(
                  child: Text(
                    'Frame: $frameLabel',
                    overflow: TextOverflow.ellipsis,
                    style: textStyle,
                  ),
                )
              else
                const Spacer(),
              Text(
                frameCount == 0
                    ? '0 / 0'
                    : '${_currentFrame + 1} / $frameCount',
                style: textStyle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarRaceRenderEntry {
  final String key;
  final int slot;
  double value = 0;

  _BarRaceRenderEntry(this.key, this.slot);
}

int _compareBarRaceRenderEntries(
  _BarRaceRenderEntry a,
  _BarRaceRenderEntry b,
) => b.value.compareTo(a.value);

/// Fixed-key interpolation buffer reused for every animation tick.
class _BarRaceRenderData {
  final List<_BarRaceRenderEntry> entries;
  final List<double> _fromValues;
  final List<double> _toValues;
  final Map<String, int> _indexByKey;

  _BarRaceRenderData(List<String> keys)
    : entries = List<_BarRaceRenderEntry>.generate(
        keys.length,
        (index) => _BarRaceRenderEntry(keys[index], index),
        growable: false,
      ),
      _fromValues = List<double>.filled(keys.length, 0, growable: false),
      _toValues = List<double>.filled(keys.length, 0, growable: false),
      _indexByKey = {
        for (var index = 0; index < keys.length; index++) keys[index]: index,
      };

  void setTransition(
    Map<String, double> fromValues,
    Map<String, double> toValues,
  ) {
    for (final entry in _indexByKey.entries) {
      _fromValues[entry.value] = fromValues[entry.key] ?? 0;
      _toValues[entry.value] = toValues[entry.key] ?? 0;
    }
  }

  void update(double progress) {
    final t = progress.clamp(0.0, 1.0).toDouble();
    for (final entry in entries) {
      final from = _fromValues[entry.slot];
      entry.value = from + (_toValues[entry.slot] - from) * t;
    }
    entries.sort(_compareBarRaceRenderEntries);
  }
}

class _BarRacePainter extends ChartPainterBase {
  final BarRaceChartConfig cfg;
  final _BarRaceRenderData renderData;
  final Animation<double> animation;
  final String frameLabel;
  final Map<String, ui.Image> markerImages;
  final String dataSignature;
  _BarRacePainter({
    required this.cfg,
    required this.renderData,
    required this.animation,
    required this.frameLabel,
    required this.markerImages,
    required this.dataSignature,
  }) : super(theme: cfg.theme, repaint: animation);

  @override
  bool shouldRepaintChart(covariant _BarRacePainter o) =>
      o.cfg != cfg ||
      o.renderData != renderData ||
      o.animation != animation ||
      o.frameLabel != frameLabel ||
      o.markerImages != markerImages ||
      o.dataSignature != dataSignature;

  @override
  void paint(Canvas canvas, Size size) {
    if (cfg.maxBars <= 0 || renderData.entries.isEmpty) return;
    renderData.update(animation.value);
    final entries = renderData.entries;
    const padL = 8.0, padR = 16.0, padT = 8.0, padB = 16.0;
    const valueW = 52.0;
    final hasMarkers = cfg.markers.isNotEmpty;
    final markerW = hasMarkers ? _maxMarkerSize() + 10 : 0.0;
    final labelW = hasMarkers ? 144.0 : 110.0;
    final labelTextW = math.max(40.0, labelW - markerW);
    final plotW = size.width - padL - padR - labelW - valueW;
    final n = math.min(cfg.maxBars, entries.length).toInt();
    final rowH = (size.height - padT - padB) / n;
    final barH = rowH * 0.62;
    final maxVal = entries.first.value;

    // Frame watermark
    final wm = textPainterCache.get(
      frameLabel,
      theme.typography.titleStyle.copyWith(
        color: theme.titleColor.withValues(alpha: 0.06),
        fontSize: 56,
        fontWeight: FontWeight.w900,
      ),
    );
    wm.paint(
      canvas,
      Offset(size.width / 2 - wm.width / 2, size.height / 2 - wm.height / 2),
    );

    for (int i = 0; i < n; i++) {
      final e = entries[i];
      final color = theme.palette.colorObjectAt(e.key.hashCode.abs() % 10);
      final cy = padT + (i + 0.5) * rowH;
      final barLen = maxVal > 0 ? (e.value / maxVal) * plotW : 0.0;

      // Bar
      final barRect = Rect.fromLTWH(padL + labelW, cy - barH / 2, barLen, barH);
      _drawRoundedTopRect(
        canvas,
        barRect,
        4,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      if (hasMarkers) {
        final markerSize = cfg.markers[e.key]?.size ?? _maxMarkerSize();
        final markerRect = Rect.fromCenter(
          center: Offset(padL + markerW / 2, cy),
          width: markerSize,
          height: markerSize,
        );
        _drawMarker(canvas, e.key, markerRect, color);
      }

      // Label
      final lbl = textPainterCache.get(
        e.key,
        theme.typography.axisLabelStyle.copyWith(
          color: theme.titleColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        maxWidth: labelTextW - 8,
        align: TextAlign.right,
      );
      lbl.paint(
        canvas,
        Offset(
          padL + markerW + labelTextW - lbl.width - 6,
          cy - lbl.height / 2,
        ),
      );

      // Value
      final fmtVal = e.value >= 1e9
          ? '${(e.value / 1e9).toStringAsFixed(1)}B'
          : e.value >= 1e6
          ? '${(e.value / 1e6).toStringAsFixed(1)}M'
          : e.value >= 1e3
          ? '${(e.value / 1e3).toStringAsFixed(1)}K'
          : e.value.toStringAsFixed(0);
      final vtp = textPainterCache.get(
        fmtVal,
        theme.typography.axisLabelStyle.copyWith(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      );
      vtp.paint(
        canvas,
        Offset(padL + labelW + barLen + 6, cy - vtp.height / 2),
      );
    }
  }

  double _maxMarkerSize() {
    if (cfg.markers.isEmpty) return 0;
    return cfg.markers.values.fold<double>(
      0,
      (maxSize, marker) => math.max(maxSize, marker.size),
    );
  }

  void _drawMarker(
    Canvas canvas,
    String label,
    Rect rect,
    Color fallbackColor,
  ) {
    final marker = cfg.markers[label];
    if (marker == null) return;

    final radius = math.min(marker.borderRadius, rect.shortestSide / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final backgroundColor = _safeColor(
      marker.backgroundColor,
      fallbackColor.withValues(alpha: 0.16),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    if (marker.borderWidth > 0) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = _safeColor(marker.borderColor, fallbackColor)
          ..style = PaintingStyle.stroke
          ..strokeWidth = marker.borderWidth
          ..isAntiAlias = true,
      );
    }

    final contentRect = rect.deflate(marker.padding);
    final image = markerImages[label];
    if (image != null) {
      final inputSize = Size(image.width.toDouble(), image.height.toDouble());
      final fitted = applyBoxFit(BoxFit.cover, inputSize, contentRect.size);
      final src = Alignment.center.inscribe(
        fitted.source,
        Offset.zero & inputSize,
      );
      final dst = Alignment.center.inscribe(fitted.destination, contentRect);
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(contentRect, Radius.circular(radius)),
      );
      canvas.drawImageRect(image, src, dst, Paint()..isAntiAlias = true);
      canvas.restore();
      return;
    }

    final markerText = (marker.text?.isNotEmpty ?? false)
        ? marker.text!
        : (label.isEmpty ? '?' : label.substring(0, 1));
    final tp = textPainterCache.get(
      markerText,
      theme.typography.axisLabelStyle.copyWith(
        color: _safeColor(marker.borderColor, fallbackColor),
        fontSize: contentRect.height * 0.52,
        fontWeight: FontWeight.w800,
      ),
      maxWidth: contentRect.width,
      align: TextAlign.center,
    );
    tp.paint(
      canvas,
      Offset(
        contentRect.center.dx - tp.width / 2,
        contentRect.center.dy - tp.height / 2,
      ),
    );
  }

  Color _safeColor(String? value, Color fallback) {
    if (value == null || value.isEmpty) return fallback;
    try {
      return colorCache.resolve(value);
    } catch (_) {
      return fallback;
    }
  }
}
