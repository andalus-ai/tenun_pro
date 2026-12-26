import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_pro/tenun_pro_globe.dart';

void main() {
  group('GlobeGeoJsonDataset', () {
    test('decodes feature collections and converts geometry to layers', () {
      final dataset = GlobeGeoJsonDataset.decode('''
{
  "type": "FeatureCollection",
  "features": [
    {
      "type": "Feature",
      "id": "island",
      "properties": {"name": "Island"},
      "geometry": {
        "type": "Polygon",
        "coordinates": [[[106.0, -6.0], [107.0, -6.0], [107.0, -7.0], [106.0, -6.0]]]
      }
    },
    {
      "type": "Feature",
      "id": "city",
      "properties": {"name": "Jakarta"},
      "geometry": {"type": "Point", "coordinates": [106.8, -6.2]}
    },
    {
      "type": "Feature",
      "id": "route",
      "properties": {},
      "geometry": {"type": "LineString", "coordinates": [[106.8, -6.2], [139.7, 35.6]]}
    }
  ]
}
''');

      expect(dataset.features, hasLength(3));
      expect(dataset.features[0].polygons.single.first.latitude, -6);
      expect(dataset.features[0].polygonHoles.single, isEmpty);
      expect(dataset.features[1].points.single.longitude, 106.8);

      final layers = dataset.toLayers();
      expect(layers, hasLength(3));
      expect(layers[0], isA<GlobePolygonLayer>());
      expect(layers[1], isA<GlobeArcLayer>());
      expect(layers[2], isA<GlobePointLayer>());
      expect(
        (layers.last as GlobePointLayer).points.single.label,
        'Jakarta',
      );
    });

    test('supports MultiPolygon, MultiLineString and GeometryCollection', () {
      final dataset = GlobeGeoJsonDataset.fromMap({
        'type': 'Feature',
        'id': 'mixed',
        'properties': <String, Object?>{},
        'geometry': {
          'type': 'GeometryCollection',
          'geometries': [
            {
              'type': 'MultiPolygon',
              'coordinates': [
                [[[0, 0], [1, 0], [1, 1], [0, 0]]],
                [[[2, 2], [3, 2], [3, 3], [2, 2]]],
              ],
            },
            {
              'type': 'MultiLineString',
              'coordinates': [
                [[0, 0], [1, 1]],
                [[2, 2], [3, 3]],
              ],
            },
          ],
        },
      });

      expect(dataset.features.single.polygons, hasLength(2));
      expect(dataset.features.single.lines, hasLength(2));
    });

    test('rejects invalid WGS84 coordinates', () {
      expect(
        () => GlobeGeoJsonDataset.fromMap({
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [181, 0],
          },
        }),
        throwsFormatException,
      );
    });

    test('rejects unsupported root objects', () {
      expect(
        () => GlobeGeoJsonDataset.fromMap({'type': 'Polygon'}),
        throwsFormatException,
      );
    });
  });
}
