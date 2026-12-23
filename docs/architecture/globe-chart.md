# Tenun Pro 3D Earth Globe

## Purpose

The globe is a Pro-owned geospatial visualization surface. It is separate from
the existing 2D choropleth implementation and is exposed through the focused
`package:tenun_pro/tenun_pro_globe.dart` entrypoint.

## Layer pipeline

`GlobeChartConfig` owns an immutable, z-index ordered list of `GlobeLayer`
instances. The renderer skips hidden or transparent layers and paints each
visible layer in an isolated opacity save-layer.

Initial layer implementations:

- `GlobeGraticuleLayer`: latitude/longitude reference grid.
- `GlobePolygonLayer`: geographic polygon fills and boundaries.
- `GlobeArcLayer`: sampled great-circle routes and connections.
- `GlobePointLayer`: point markers and optional labels.

Each layer has a stable id, visibility, opacity, and z-index. Callers update a
layer by replacing its immutable instance in a new config.

## Projection and camera

The Canvas renderer uses a perspective-adjusted 3D sphere projection with
front-hemisphere visibility clipping. `GlobeCamera` exposes geographic
orientation (latitude/longitude), tilt, roll, zoom, and perspective strength.
Zoom scales the globe and its clipping surface together; perspective is bounded
to keep the projection numerically stable.

`GlobeChartConfig` exposes initial camera values and a configurable lighting
alignment. The widget supports one-pointer globe rotation and two-pointer
pinch zoom, tilt, and roll. The sphere, atmosphere, and layer stack share the
same camera transform.

This is a software-projected 3D renderer on Flutter Canvas, not yet a GPU mesh
or shader-based renderer. It deliberately keeps the public layer contracts
independent of the eventual high-detail rendering backend.

## Planned extensions

1. Add raster/texture and elevation providers behind explicit data-source
   contracts; do not bundle proprietary or network-dependent basemaps.
2. Add choropleth, heatmap, weather, satellite, labels, and custom shader
   layers as separate implementations.
3. Add picking/hover callbacks, camera inertia, and a public camera controller.
4. Integrate a dedicated `ChartType.globe` registry type after the matching
   enum/parser change is released by `tenun_core`. Until then, the widget is
   deliberately available as a focused standalone Pro component and does not
   masquerade as the 2D `choropleth` chart type.
5. Add optional high-detail rendering backends without changing the public
   layer contracts.

## Performance rules

- Keep layer data immutable and pre-normalized at update time.
- Keep rendering inside a RepaintBoundary.
- Keep globe projection and clipping in the renderer; do not couple layer data
  models to widgets.
- Add spatial indexing and point/arc decimation before targeting very large
  live datasets.
- Respect reduced-motion policy when camera inertia or animated data layers
  are introduced.
