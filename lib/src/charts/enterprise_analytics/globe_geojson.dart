import 'dart:convert';

import 'package:flutter/material.dart';

import 'globe_chart.dart';

/// A parsed GeoJSON feature with its original properties and normalized
/// geographic primitives. Coordinates are stored as latitude/longitude pairs.
class GlobeGeoJsonFeature {
  GlobeGeoJsonFeature({
    required this.id,
    required this.geometryType,
    required Map<String, Object?> properties,
    required List<List<GlobeCoordinate>> polygons,
    required List<List<GlobeCoordinate>> lines,
    required List<GlobeCoordinate> points,
    required List<List<List<GlobeCoordinate>>> polygonHoles,
  }) : properties = Map.unmodifiable(properties),
       polygons = List.unmodifiable(
         polygons.map((ringSet) => List<GlobeCoordinate>.unmodifiable(ringSet)),
       ),
       lines = List.unmodifiable(
         lines.map((line) => List<GlobeCoordinate>.unmodifiable(line)),
       ),
       points = List.unmodifiable(points),
       polygonHoles = List.unmodifiable(
         polygonHoles.map((rings) => List<List<GlobeCoordinate>>.unmodifiable(
           rings.map(List<GlobeCoordinate>.unmodifiable),
         )),
       );

  final String id;
  final String geometryType;
  final Map<String, Object?> properties;

  /// Polygon outer rings. Inner rings are retained separately in [polygonHoles].
  final List<List<GlobeCoordinate>> polygons;

  /// LineString and MultiLineString paths.
  final List<List<GlobeCoordinate>> lines;

  /// Point and MultiPoint coordinates.
  final List<GlobeCoordinate> points;

  /// Inner rings associated with each polygon, indexed by polygon.
  final List<List<List<GlobeCoordinate>>> polygonHoles;
}

/// A validated, immutable GeoJSON FeatureCollection.
///
/// The decoder supports FeatureCollection, Feature, Polygon, MultiPolygon,
/// LineString, MultiLineString, Point, MultiPoint and GeometryCollection.
/// Unsupported or malformed geometries fail with [FormatException] rather
/// than being silently rendered at incorrect locations.
class GlobeGeoJsonDataset {
  GlobeGeoJsonDataset(Iterable<GlobeGeoJsonFeature> features)
    : features = List.unmodifiable(features);

  final List<GlobeGeoJsonFeature> features;

  factory GlobeGeoJsonDataset.decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      rethrow;
    }
    return GlobeGeoJsonDataset.fromMap(decoded);
  }

  factory GlobeGeoJsonDataset.fromMap(Object? value) {
    final root = _asMap(value, 'GeoJSON root');
    final type = root['type'];
    final features = <GlobeGeoJsonFeature>[];

    if (type == 'FeatureCollection') {
      final rawFeatures = root['features'];
      if (rawFeatures is! List) {
        throw const FormatException('FeatureCollection.features must be an array.');
      }
      for (var i = 0; i < rawFeatures.length; i++) {
        features.add(_parseFeature(rawFeatures[i], i.toString()));
      }
    } else if (type == 'Feature') {
      features.add(_parseFeature(root, '0'));
    } else {
      throw FormatException('Expected FeatureCollection or Feature, got $type.');
    }

    return GlobeGeoJsonDataset(features);
  }

  /// Builds the built-in polygon and point layers from this dataset.
  ///
  /// Polygon holes are preserved by the data model but are not yet cut out by
  /// the current Canvas polygon renderer. Callers can style features before
  /// constructing layers; feature properties remain available for that step.
  List<GlobeLayer> toLayers({
    String idPrefix = 'geojson',
    Color? polygonFill,
    Color? polygonStroke,
    Color? pointColor,
    double polygonOpacity = .72,
  }) {
    final polygons = <GlobePolygon>[];
    final points = <GlobePoint>[];
    final arcs = <GlobeArc>[];

    for (final feature in features) {
      for (var i = 0; i < feature.polygons.length; i++) {
        final ring = feature.polygons[i];
        if (ring.length < 3) continue;
        polygons.add(
          GlobePolygon(
            id: '${feature.id}-polygon-$i',
            coordinates: ring,
            fillColor: polygonFill ?? const Color(0xFF2E9D82),
            strokeColor: polygonStroke ?? const Color(0xFFB8E4D8),
          ),
        );
      }
      for (var i = 0; i < feature.points.length; i++) {
        points.add(
          GlobePoint(
            id: '${feature.id}-point-$i',
            coordinate: feature.points[i],
            label: feature.properties['name']?.toString(),
            color: pointColor ?? const Color(0xFFFFC857),
          ),
        );
      }
      for (var lineIndex = 0; lineIndex < feature.lines.length; lineIndex++) {
        final line = feature.lines[lineIndex];
        for (var i = 1; i < line.length; i++) {
          arcs.add(
            GlobeArc(
              id: '${feature.id}-line-$lineIndex-segment-$i',
              from: line[i - 1],
              to: line[i],
              color: polygonStroke ?? const Color(0xFFB8E4D8),
              width: 1,
            ),
          );
        }
      }
    }

    final layers = <GlobeLayer>[];
    if (polygons.isNotEmpty) {
      layers.add(
        GlobePolygonLayer(
          id: '$idPrefix-polygons',
          polygons: polygons,
          opacity: polygonOpacity,
          zIndex: 20,
        ),
      );
    }
    if (arcs.isNotEmpty) {
      layers.add(
        GlobeArcLayer(id: '$idPrefix-lines', arcs: arcs, zIndex: 30),
      );
    }
    if (points.isNotEmpty) {
      layers.add(
        GlobePointLayer(id: '$idPrefix-points', points: points, zIndex: 40),
      );
    }
    return List.unmodifiable(layers);
  }
}

GlobeGeoJsonFeature _parseFeature(Object? value, String fallbackId) {
  final feature = _asMap(value, 'Feature');
  if (feature['type'] != 'Feature') {
    throw const FormatException('FeatureCollection entries must be Features.');
  }
  final rawProperties = feature['properties'];
  final properties = rawProperties == null
      ? <String, Object?>{}
      : Map<String, Object?>.from(_asMap(rawProperties, 'Feature.properties'));
  final id = feature['id']?.toString() ?? fallbackId;
  final polygons = <List<GlobeCoordinate>>[];
  final lines = <List<GlobeCoordinate>>[];
  final points = <GlobeCoordinate>[];
  final holes = <List<List<GlobeCoordinate>>>[];

  void parseGeometry(Object? rawGeometry) {
    if (rawGeometry == null) return;
    final geometry = _asMap(rawGeometry, 'Geometry');
    final geometryType = geometry['type'];
    final coordinates = geometry['coordinates'];
    switch (geometryType) {
      case 'Point':
        points.add(_coordinate(coordinates));
        break;
      case 'MultiPoint':
        for (final item in _asList(coordinates, 'MultiPoint.coordinates')) {
          points.add(_coordinate(item));
        }
        break;
      case 'LineString':
        lines.add(_line(coordinates, 'LineString.coordinates'));
        break;
      case 'MultiLineString':
        for (final item in _asList(coordinates, 'MultiLineString.coordinates')) {
          lines.add(_line(item, 'MultiLineString line'));
        }
        break;
      case 'Polygon':
        final rings = _rings(coordinates, 'Polygon.coordinates');
        if (rings.isNotEmpty) {
          polygons.add(rings.first);
          holes.add(rings.skip(1).toList());
        }
        break;
      case 'MultiPolygon':
        for (final polygon in _asList(coordinates, 'MultiPolygon.coordinates')) {
          final rings = _rings(polygon, 'MultiPolygon polygon');
          if (rings.isNotEmpty) {
            polygons.add(rings.first);
            holes.add(rings.skip(1).toList());
          }
        }
        break;
      case 'GeometryCollection':
        final geometries = geometry['geometries'];
        for (final item in _asList(geometries, 'GeometryCollection.geometries')) {
          parseGeometry(item);
        }
        break;
      default:
        throw FormatException('Unsupported GeoJSON geometry type: $geometryType.');
    }
  }

  parseGeometry(feature['geometry']);
  return GlobeGeoJsonFeature(
    id: id,
    geometryType: _geometrySummary(feature['geometry']),
    properties: properties,
    polygons: polygons,
    lines: lines,
    points: points,
    polygonHoles: holes,
  );
}

String _geometrySummary(Object? raw) {
  if (raw == null) return 'GeometryCollection';
  final map = _asMap(raw, 'Geometry');
  return map['type']?.toString() ?? 'Unknown';
}

List<List<GlobeCoordinate>> _rings(Object? value, String field) {
  return _asList(value, field)
      .map((ring) => _line(ring, field))
      .toList(growable: false);
}

List<GlobeCoordinate> _line(Object? value, String field) {
  final coordinates = _asList(value, field)
      .map(_coordinate)
      .toList(growable: false);
  if (coordinates.length < 2) {
    throw FormatException('$field must contain at least two positions.');
  }
  return coordinates;
}

GlobeCoordinate _coordinate(Object? value) {
  final pair = _asList(value, 'Position');
  if (pair.length < 2 || pair[0] is! num || pair[1] is! num) {
    throw const FormatException('A GeoJSON position must contain [longitude, latitude].');
  }
  final longitude = (pair[0] as num).toDouble();
  final latitude = (pair[1] as num).toDouble();
  if (!longitude.isFinite || !latitude.isFinite ||
      longitude < -180 || longitude > 180 ||
      latitude < -90 || latitude > 90) {
    throw const FormatException('GeoJSON position is outside valid WGS84 bounds.');
  }
  return GlobeCoordinate(latitude: latitude, longitude: longitude);
}

Map<String, Object?> _asMap(Object? value, String field) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw FormatException('$field must be an object.');
}

List<Object?> _asList(Object? value, String field) {
  if (value is List) return value.cast<Object?>();
  throw FormatException('$field must be an array.');
}
