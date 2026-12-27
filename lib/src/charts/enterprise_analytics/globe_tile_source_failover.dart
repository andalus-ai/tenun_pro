import 'dart:typed_data';

import 'globe_tiles.dart';

typedef GlobeTileSourceFailoverPredicate = bool Function(
  GlobeRasterTileSource source,
  Object error,
);

class GlobeTileSourceAttribution {
  const GlobeTileSourceAttribution({
    required this.sourceId,
    required this.sourceName,
    required this.attribution,
    this.license,
  });
  final String sourceId;
  final String sourceName;
  final String attribution;
  final String? license;
}

class GlobeTileSourceFailure {
  const GlobeTileSourceFailure({
    required this.sourceId,
    required this.sourceName,
    required this.error,
    required this.stackTrace,
  });
  final String sourceId;
  final String sourceName;
  final Object error;
  final StackTrace stackTrace;
}

class GlobeTileSourceFailoverException implements Exception {
  GlobeTileSourceFailoverException({
    required this.coordinate,
    required Iterable<GlobeTileSourceFailure> failures,
  }) : failures = List.unmodifiable(failures);

  final GlobeTileCoordinate coordinate;
  final List<GlobeTileSourceFailure> failures;

  @override
  String toString() =>
      'GlobeTileSourceFailoverException(${coordinate.toString()}, '
      '${failures.length} provider failures)';
}

bool _defaultFailoverPredicate(
  GlobeRasterTileSource source,
  Object error,
) => true;

/// Tries raster providers in priority order when a tile is unavailable.
///
/// Coordinates remain canonical XYZ. Before each attempt, y is converted to
/// the candidate provider's configured XYZ/TMS convention. Providers outside
/// the requested zoom range are skipped. All providers must use the same tile
/// pixel size.
///
/// Pool metadata includes every provider's attribution and license because
/// cached bytes may have come from any provider. Use [lastSuccessfulSourceId]
/// and [onSourceSelected] for diagnostics. Display the complete [attributions]
/// list unless the application persists per-tile provider provenance.
///
/// The wrapper does not own provider health, retry timing, credentials,
/// connectivity, or networking. Inject [shouldFailover] to stop on permanent
/// failures. A null response advances to the next eligible provider.
class GlobeFailoverRasterTileSource implements GlobeProvenanceRasterTileSource {
  GlobeFailoverRasterTileSource({
    required Iterable<GlobeRasterTileSource> sources,
    String id = 'globe-failover',
    String name = 'Multi-source raster tiles',
    GlobeTileSourceFailoverPredicate shouldFailover =
        _defaultFailoverPredicate,
    this.onSourceSelected,
  })  : sources = List.unmodifiable(sources),
        _id = id,
        _name = name,
        shouldFailover = shouldFailover {
    if (this.sources.isEmpty) {
      throw ArgumentError('At least one raster tile source is required.');
    }
    if (_id.trim().isEmpty || _name.trim().isEmpty) {
      throw ArgumentError('Failover source id and name are required.');
    }
    final ids = <String>{};
    int? tileSize;
    for (final source in this.sources) {
      final sourceMetadata = source.metadata;
      sourceMetadata.validate();
      if (!ids.add(sourceMetadata.id)) {
        throw ArgumentError('Raster source ids must be unique in a failover pool.');
      }
      tileSize ??= sourceMetadata.tileSize;
      if (sourceMetadata.tileSize != tileSize) {
        throw ArgumentError(
          'All failover sources must use the same tile pixel size.',
        );
      }
    }
  }

  final List<GlobeRasterTileSource> sources;
  final String _id;
  final String _name;
  final GlobeTileSourceFailoverPredicate shouldFailover;
  final void Function(GlobeTileSourceMetadata source)? onSourceSelected;

  /// Provider id that most recently supplied a successful tile.
  String? lastSuccessfulSourceId;

  @override
  late final GlobeTileSourceMetadata metadata = _buildMetadata();

  /// Complete provider attribution and license notices for this pool.
  late final List<GlobeTileSourceAttribution> attributions =
      List.unmodifiable(
    sources.map(
      (source) => GlobeTileSourceAttribution(
        sourceId: source.metadata.id,
        sourceName: source.metadata.name,
        attribution: source.metadata.attribution,
        license: source.metadata.license,
      ),
    ),
  );

  GlobeTileSourceMetadata _buildMetadata() {
    final minZoom = sources
        .map((source) => source.metadata.minZoom)
        .reduce((a, b) => a < b ? a : b);
    final maxZoom = sources
        .map((source) => source.metadata.maxZoom)
        .reduce((a, b) => a > b ? a : b);
    final primary = sources.first.metadata;
    final attribution = attributions
        .map((item) => '${item.sourceName}: ${item.attribution}')
        .join(' | ');
    final licenses = attributions
        .where((item) => item.license != null && item.license!.trim().isNotEmpty)
        .map((item) => '${item.sourceName}: ${item.license}')
        .join(' | ');
    return GlobeTileSourceMetadata(
      id: _id,
      name: _name,
      attribution: attribution,
      license: licenses.isEmpty ? null : licenses,
      minZoom: minZoom,
      maxZoom: maxZoom,
      tileSize: primary.tileSize,
      scheme: GlobeTileScheme.xyz,
    );
  }

  @override
  Future<Uint8List?> loadTile(GlobeTileRequest request) async =>
      (await loadTileWithProvenance(request))?.bytes;

  @override
  Future<GlobeTileLoadResult?> loadTileWithProvenance(
    GlobeTileRequest request,
  ) async {
    final failures = <GlobeTileSourceFailure>[];
    var eligibleSourceCount = 0;
    for (final source in sources) {
      final sourceMetadata = source.metadata;
      if (request.coordinate.zoom < sourceMetadata.minZoom ||
          request.coordinate.zoom > sourceMetadata.maxZoom) {
        continue;
      }
      eligibleSourceCount++;
      final sourceRequest = GlobeTileRequest(
        coordinate: request.coordinate,
        sourceY: request.coordinate.sourceY(sourceMetadata.scheme),
      );
      try {
        final GlobeTileLoadResult? result;
        if (source is GlobeProvenanceRasterTileSource) {
          result = await source.loadTileWithProvenance(sourceRequest);
        } else {
          final bytes = await source.loadTile(sourceRequest);
          result = bytes == null
              ? null
              : GlobeTileLoadResult(
                  bytes: bytes,
                  provenance: GlobeTileProvenance.fromMetadata(sourceMetadata),
                );
        }
        if (result == null) continue;
        lastSuccessfulSourceId = sourceMetadata.id;
        onSourceSelected?.call(sourceMetadata);
        return GlobeTileLoadResult(
          bytes: result.bytes,
          provenance: result.provenance ??
              GlobeTileProvenance.fromMetadata(sourceMetadata),
        );
      } catch (error, stackTrace) {
        failures.add(
          GlobeTileSourceFailure(
            sourceId: sourceMetadata.id,
            sourceName: sourceMetadata.name,
            error: error,
            stackTrace: stackTrace,
          ),
        );
        if (!shouldFailover(source, error)) {
          Error.throwWithStackTrace(error, stackTrace);
        }
      }
    }
    if (eligibleSourceCount == 0) {
      throw RangeError(
        'No failover source supports zoom ${request.coordinate.zoom}.',
      );
    }
    if (failures.isNotEmpty) {
      throw GlobeTileSourceFailoverException(
        coordinate: request.coordinate,
        failures: failures,
      );
    }
    return null;
  }
}
