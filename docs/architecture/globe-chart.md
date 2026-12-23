# Tenun Pro 3D Earth Globe

## Purpose

The globe is a Pro-owned geospatial visualization surface, separate from the
existing 2D choropleth implementation. It is exposed through the focused
`package:tenun_pro/tenun_pro_globe.dart` entrypoint.

## Layer pipeline

`GlobeChartConfig` owns an immutable, z-index ordered list of `GlobeLayer`
instances. The renderer skips hidden or transparent layers and paints each
visible layer in an isolated opacity save-layer.

Built-in layers:

- `GlobeGraticuleLayer`: latitude/longitude reference grid.
- `GlobePolygonLayer`: geographic polygon fills and boundaries.
- `GlobeArcLayer`: sampled great-circle routes and connections.
- `GlobePointLayer`: point markers and optional labels.
- `GlobeCustomLayer`: custom Canvas overlays using the shared projection.

## Projection and camera

The Canvas renderer uses a perspective-adjusted 3D sphere projection with
front-hemisphere visibility clipping. `GlobeCamera` exposes geographic
orientation, tilt, roll, zoom, and perspective strength. The widget supports
one-pointer rotation and two-pointer pinch zoom, tilt, and roll.

This is a software-projected 3D renderer on Flutter Canvas, not yet a GPU mesh
or shader renderer. The public layer contracts remain independent of a future
high-detail backend.

## Geographic data ingestion

`GlobeGeoJsonDataset` is the dependency-free ingestion boundary for GeoJSON.
It accepts FeatureCollection and Feature roots, validates WGS84 longitude and
latitude bounds, preserves feature ids/properties, and normalizes Point,
MultiPoint, LineString, MultiLineString, Polygon, MultiPolygon, and
GeometryCollection geometries.

Use `dataset.toLayers()` to produce ordinary globe layers. The adapter splits
line paths into great-circle segments and emits polygon and point layers.
Feature properties remain available for application-defined styling and
filtering. Polygon inner rings are retained in the parsed feature model, but
the current Canvas polygon renderer does not yet cut holes from fills.

The decoder does not fetch remote data, bundle Natural Earth assets, or assume
a tile provider. Applications own source licensing, network policy, caching,
and offline storage. This keeps the chart package usable in offline-first
applications and prevents accidental dependency on a proprietary basemap.

## Raster tile source foundation

`GlobeTileMath` converts WGS84 positions to canonical XYZ Web Mercator tile
coordinates and computes geographic tile bounds. Polar coordinates are clamped
to the Web Mercator latitude limit. Tile matrix coordinates are validated.

`GlobeRasterTileSource` is the provider boundary. A source declares its id,
name, attribution, optional license, zoom range, tile size, and XYZ/TMS scheme;
applications implement tile loading and own network policy and credentials.
`GlobeTileRepository` validates requests, converts canonical XYZ y values to a
provider's TMS y convention, optionally reads/writes an application-provided
`GlobeTileCache`, and coalesces concurrent requests for the same tile.

This milestone intentionally stops at tile addressing and byte retrieval. It
does not introduce a default provider, HTTP dependency, persistent cache,
texture projection, or offline-pack format. Attribution is explicit metadata
so consuming applications can display provider credits in their map UI.\n\n`GlobeTileSelector` estimates a camera-aware visible tile set and selects a\nprovider-supported zoom level from viewport size, camera zoom, and tile size.\nIt uses bounded geographic sampling, orders tiles near the camera target first,\nand enforces a caller-supplied tile budget. It is a request-planning estimate,\nnot exact mesh/frustum intersection; a renderer should tolerate limited\nover-fetch and refine requests using its actual mesh bounds.\n\n`GlobeRasterImageCache` decodes repository bytes into Flutter images and\nmaintains a bounded least-recently-used cache by entry count and decoded pixel\nbytes. Concurrent decodes are coalesced. Renderers acquire explicit leases and\nmust release them when no longer painting; leased images are never disposed\nunder an active painter, and temporary budget overflow is allowed while every\neviction candidate is leased. When a requested tile is missing, acquisition\nwalks up the XYZ parent chain and returns the correct source rectangle within\nthe nearest available ancestor image, enabling progressive lower-resolution\ncoverage. The decoder is injectable; the default uses Flutter's image codec.\n\nThe cache owns decoded image lifecycle only. It does not implement GPU mesh\nprojection, shader sampling, network loading, persistent storage, or provider\npolicy. The existing Canvas globe remains a software-projected vector renderer.

## Planned extensions

1. Add a raster texture layer and tile-to-sphere UV projection over the decoded-image cache.
2. Add elevation providers, terrain relief, and vertical datum metadata.
3. Add polygon hole rendering, antimeridian splitting, and spatial indexing.
4. Add choropleth, heatmap, weather, satellite, and terrain layers.
5. Add picking/hover callbacks, camera inertia, and a public camera controller.
6. Add optional high-detail GPU rendering without changing public data models.

## Performance rules

- Keep feature and layer data immutable and normalized at ingestion time.
- Keep rendering inside a RepaintBoundary.
- Keep network, decoding, caching, and licensing outside the painter.
- Add spatial indexing and point/arc decimation before targeting very large
  live datasets.
- Respect reduced-motion policy when camera inertia or animated data layers
  are introduced.
