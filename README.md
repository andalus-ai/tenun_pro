# Tenun Pro

Commercial add-ons for Tenun financial and enterprise charting.

`tenun` should remain the Apache/free-tier core package for the rendering
pipeline, standard charts, JSON configuration, and basic interaction plumbing.
`tenun_pro` is the commercial package for higher-value product surfaces:

- Financial charts such as candlestick, OHLC, and trading views.
- Enterprise analytics charts such as heatmap, treemap, box plot, violin,
  Gantt, waterfall, Sankey, sunburst, graph, and AI/ML diagnostics.
- Advanced interaction infrastructure such as sync groups and drill-down.
- Export infrastructure for commercial dashboard workflows.

## Usage

```dart
import 'package:tenun_pro/tenun_pro.dart';

void main() {
  TenunProLicenseStore.configure(
    const TenunProLicense(
      key: 'your-license-key',
      plan: 'enterprise',
    ),
  );

  registerTenunProCharts(
    licensePolicy: TenunProLicensePolicy.requireConfigured,
  );
}
```

Focused entrypoints are available for smaller commercial apps:

```dart
import 'package:tenun_pro/tenun_pro_financial.dart';

void main() {
  registerTenunProFinancialCharts(
    licensePolicy: TenunProLicensePolicy.requireConfigured,
  );
}
```

Omit `licensePolicy` for permissive local development and showcase previews.

Licenses can also be restricted to specific commercial sections:

```dart
TenunProLicenseStore.configure(
  const TenunProLicense(
    key: 'your-license-key',
    plan: 'financial',
    entitlements: {TenunProEntitlement.financial},
  ),
);
```

An empty entitlement set means the license can access the full commercial
surface.

## Package Manifest

`tenunProPackageManifest` is the source of truth for commercial sections,
entitlements, bundles, chart types, and focused public entrypoints:

```dart
final financial = tenunProPackageManifest.sectionForEntitlement(
  TenunProEntitlement.financial,
);
```

Use the manifest for docs, showcase filtering, license checks, and source
migration audits instead of creating separate section maps.

The manifest also tracks the current physical source location for each Pro
section:

```dart
final sourceAudit = auditTenunProSourceSplit();
final nextBatch = sourceAudit.nextBatch;
final progress = sourceAudit.sectionProgress['financial'];
final readiness = auditTenunProMigrationReadiness();
final releaseAudit = auditTenunProReleaseReadiness(
  corePublicExportPaths: const ['charts/bar/bar_chart.dart'],
);
final validation = tenunProPackageManifest.validate();
```

Use `sourceAudit.migrationBatches` or `sourceAudit.nextBatch` to migrate the
remaining implementation files from `tenun` into `tenun_pro` one commercial
section at a time. These batches only include sections with non-empty
`pendingSourcePaths`.
`sourcePaths` keeps the full historical source inventory for a section, while
`migratedSourcePaths` and `pendingSourcePaths` split that inventory into
completed and actionable migration work.

Use `auditTenunProMigrationReadiness()` when build tooling needs a concise
answer about whether Pro-owned public API and registration adapters are
complete, which implementation batch is next, and which source/target paths
belong to that batch.

Use `auditTenunProReleaseReadiness()` before packaging to combine the package
boundary audit, manifest validation, migration readiness, and Apache core
public-API leak checks. Its `isReadyForImplementationMigration` flag is only
true while a clean package still has implementation batches to move; once the
split is complete, use `isImplementationMigrationComplete` and
`isReadyForRelease`. Pass `legacyPublicExportPaths` when auditing a temporary
compatibility barrel such as `package:tenun/tenun.dart`; commercial exports in
that barrel appear under `legacyPublicApiLeaks` and keep
`isReadyForStrictCorePackageRelease` false until the broad surface is migrated.

Use `tenunProPackageManifest.validate()` to catch duplicate sections,
duplicated chart types, invalid package paths, stale current source paths, and
missing Pro-owned adapters. Build or release scripts can pass a `pathExists`
callback for stricter filesystem-backed checks.

All commercial public APIs and registrations are already owned by `tenun_pro`
through phase-1 adapters. All commercial implementation sections are now marked
as physically owned by `tenun_pro`; `sourcePaths` preserves the legacy core
source inventory for migration history, while `currentSourcePaths` points at the
current Pro implementation surface. The Financial family lives under
`tenun_pro/lib/src/charts/financial`. Advanced Cartesian keeps Bubble under
`tenun_pro/lib/src/charts/advanced_cartesian/bubble` and the commercial Bar
variants under `tenun_pro/lib/src/charts/advanced_cartesian/bar`. The Slope,
Dumbbell, and Area Bump comparison charts live under
`tenun_pro/lib/src/charts/advanced_cartesian/comparison`. The
standalone multi-X-axis, line-style-item, large-scale-area, and time-axis-area
charts now live under `tenun_pro/lib/src/charts/advanced_cartesian/line_area`.
The remaining line/area variants from the former core `line_area_variants.dart`
file are split into focused Pro files under
`tenun_pro/lib/src/charts/advanced_cartesian/line_area/line_area_variants`.
The Histogram, Lollipop, Ridgeline, Strip, and Error Bar statistical adapters
now live under `tenun_pro/lib/src/charts/advanced_cartesian/statistical`.
The Combo chart adapter now lives under
`tenun_pro/lib/src/charts/advanced_cartesian/combo`.
The manifest keeps free/core scatter under `sharedCoreDependencyPaths` because
plain scatter remains part of the Apache core surface while Pro Bubble can reuse
its simple scatter primitives.
The core Cartesian registry source has also been replaced by the Pro-owned
Advanced Cartesian registry adapter.
Advanced Pie and Radial has completed its actionable Pie/Radial source split:
Pie variants live under `tenun_pro/lib/src/charts/advanced_pie_radial/pie`,
while radial, gauge, radar, polar, bullet, and radial/network variants live
under `tenun_pro/lib/src/charts/advanced_pie_radial/radial`. The manifest keeps
free/core simple bar under `sharedCoreDependencyPaths` because the Pro radial
simple widgets reuse the Apache core style primitives.
The large Pie variants implementation is also split into focused part files
under `tenun_pro/lib/src/charts/advanced_pie_radial/pie/pie_chart_variants` so
future Pro-only Pie variants can be added without growing a single giant file.
Enterprise Analytics has completed its actionable source split. Direct config
implementations and simple widgets for heatmap, calendar heatmap, box plot,
boxen, violin, contour, correlation matrix, bubble matrix, and simple parallel
coordinates, plus config implementations for choropleth, sparkline, custom
charts, and the shared wordcloud implementation now live under focused Pro
barrels such as `tenun_pro/lib/src/charts/enterprise_analytics/core`. The old
matrix, calendar, geo, and common registry bundle sources are represented by
focused Pro-owned bundle adapters under
`tenun_pro/lib/src/registry/enterprise_analytics`. Hierarchy, Flow, and Graph
has completed its actionable source split too: treemap, sunburst, icicle, tree,
Sankey, Funnel, Gantt, Waterfall, Alluvial, Arc, Chord, Network, and the
hierarchy/flow/graph registry bundles now live under focused Pro barrels in
`tenun_pro/lib/src/charts/hierarchy_flow_graph` and
`tenun_pro/lib/src/registry/hierarchy_flow_graph`. Business and AI/ML has also
completed its actionable source split: S-Curve, Pareto, Indicator, Confusion
Matrix, ROC Curve, and their Business/AI registry bundles now live under
focused Pro barrels in `tenun_pro/lib/src/charts/business_ai_ml` and
`tenun_pro/lib/src/registry/business_ai_ml`. The manifest now reports all Pro
sections as physically migrated, with shared Apache primitives documented
through `sharedCoreDependencyPaths`.

## Tier Boundary

The package exposes reusable boundary metadata so docs, showcase filters,
license gates, and source-migration checks can use the same tier model:

```dart
final tier = tenunChartLicenseTierForType(ChartType.candlestick);
final audit = auditTenunPackageBoundary();
```

`TenunChartLicenseTier.apacheCore` means the chart belongs to the free Apache
surface. `TenunChartLicenseTier.commercialPro` means the chart belongs to the
commercial financial or enterprise surface.

## Package Boundary

Core apps can import `package:tenun/tenun.dart`.
Commercial apps can import `package:tenun_pro/tenun_pro.dart`, which re-exports
the core API plus pro-only financial and enterprise APIs.

`tenunProCatalogSections` groups the commercial package into financial,
enterprise analytics, hierarchy/flow/graph, advanced radial/cartesian, and
business AI/ML surfaces so future source moves can stay deliberate.


## 3D Earth Globe

Tenun Pro also provides an interactive perspective-projected 3D Earth globe with an
independent geospatial layer pipeline. Import the focused entrypoint when an
application only needs the globe:

```dart
import 'package:tenun_pro/tenun_pro_globe.dart';

final globe = GlobeChartWidget(
  config: GlobeChartConfig(
    layers: [
      const GlobeGraticuleLayer(),
      GlobePolygonLayer(id: 'regions', polygons: regions),
      GlobeArcLayer(id: 'routes', arcs: routes, zIndex: 30),
      GlobePointLayer(id: 'locations', points: locations, zIndex: 40),
    ],
  ),
);
```

Layers are immutable and independently control visibility, opacity, and
rendering order. The initial Canvas renderer supports graticules, geographic
polygons, great-circle arcs, point markers, labels, atmosphere, configurable lighting, and camera controls
for rotation, pinch zoom, tilt, and roll. The Canvas renderer is software-projected
3D (not yet a GPU mesh backend). It is a standalone widget in this release; a dedicated
`ChartType.globe` registry integration is intentionally deferred until the
matching enum/parser change is available in `tenun_core`. The existing 2D
`choropleth` chart remains unchanged.
