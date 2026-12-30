# Tenun Pro 3D Earth Globe

## Purpose

The globe is a Pro-owned geospatial visualization surface, separate from the
existing 2D choropleth implementation. It is exposed through the focused
`package:tenun_pro/tenun_pro_globe.dart` entrypoint.

## Layer pipeline

`GlobeChartConfig` owns an immutable, z-index ordered list of `GlobeLayer`
instances. The renderer skips hidden or transparent layers and paints each
visible layer in an isolated opacity save-layer.

Built-in vector layers:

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

The current implementation is a software-projected Flutter Canvas renderer.
The raster mesh path below uses Canvas textured vertices; it is not a custom
GPU shader, a hardware 3D scene, or a terrain renderer.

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

## Raster tile source and request planning

`GlobeTileMath` converts WGS84 positions to canonical XYZ Web Mercator tile
coordinates and computes geographic tile bounds. Polar coordinates are clamped
to the Web Mercator latitude limit. Tile matrix coordinates are validated.

`GlobeRasterTileSource` is the provider boundary. A source declares its id,
name, attribution, optional license, zoom range, tile size, and XYZ/TMS scheme;
applications implement tile loading and own network policy and credentials.
`GlobeTileRepository` validates requests, converts canonical XYZ y values to a
provider's TMS y convention, optionally reads/writes an application-provided
`GlobeTileCache`, and coalesces concurrent requests for the same tile.

`GlobeMemoryTileCache` is the built-in bounded LRU implementation for encoded
tile bytes. It enforces both entry-count and byte budgets, returns defensive
copies, and exposes explicit remove/clear operations. It is ephemeral and does
not claim offline persistence.

For durable reusable cache storage, implement `GlobePersistentTileCacheStore`
and compose it with `GlobePersistentTileCache`. The store persists complete
`GlobePersistentTileCacheEntry` records, including encoded bytes, schema
version, creation time, and optional actual-provider provenance. Its
`writeAtomically` operation must replace bytes and metadata together or leave
the previous entry intact. The cache namespaces keys, supports an optional
bounded `GlobeMemoryTileCache` hot tier, and writes durable storage before
updating that tier.

The persistent cache is a storage adapter, not a filesystem or database
implementation. Applications choose their persistence engine, encryption,
quota policy, compaction, and cross-process coordination. Schema version zero
and older entries are invalidated as misses; entries from a newer schema are
preserved but not read by an older app, avoiding destructive downgrade
behavior. Change the namespace when provider/style/pixel-ratio configuration
makes old bytes incompatible. Namespace clearing is scoped in both durable
and hot storage. The optional hot tier is local to one cache instance. When
multiple instances share a durable store, applications must invalidate their
hot tiers after external mutations or omit the hot tier where cross-instance
freshness is required. Same-key operations through one cache instance are serialized while unrelated tiles remain concurrent; namespace clearing waits for in-flight operations. The store adapter must make reads, atomic writes, removals, and namespace clears safe across separate instances and processes.

Persistent raster cache and explicit offline packs remain separate concepts.
The cache is a replaceable performance layer; offline packs are user-managed,
region/zoom-scoped data with manifests, integrity, journaling, retention, and
lifecycle operations. A store may implement both SPIs over one database, but
should share the underlying tile payload rather than silently duplicating it,
and must preserve the distinct deletion and retention semantics.

`GlobeTileSelector` estimates a camera-aware visible tile set and selects a
provider-supported zoom level from viewport size, camera zoom, and tile size.
It uses bounded geographic sampling, orders tiles near the camera target first,
and enforces a caller-supplied tile budget. It is a request-planning estimate,
not exact mesh/frustum intersection; the renderer can still over-fetch a small
number of tiles around the visible boundary.

### Sharing persistent cache and offline-pack tile payloads

Applications that want one physical encoded tile payload for both the reusable
raster cache and saved offline packs can implement
`GlobeSharedTilePayloadStore`. It stores bytes by a stable payload identity
and tracks independent owner references. The backend must atomically replace
one owner reference, reject different bytes for an already-used payload key,
and reclaim bytes only after the final owner releases them.

`GlobeSharedPayloadTileCacheStore` adapts that backend to
`GlobePersistentTileCacheStore`; `GlobeSharedPayloadOfflineTilePackStore`
adapts it to `GlobeOfflineTilePackStore` while delegating manifests to a
metadata-only `GlobeOfflineTilePackMetadataStore`. Both adapters use
canonical source-id/XYZ-coordinate payload identities by default. A cache
adapter can inject `payloadKeyResolver` when style, pixel ratio, language,
or another byte-affecting variant is not already represented in the source
id. The same identity mapping must be used by cache and pack adapters for
deduplication to occur.

Ownership is deliberately separate from bytes. Clearing a cache namespace
releases only cache-entry references; deleting a pack releases only that
pack's references. A payload remains available while any owner still
references it. Pack manifest metadata and tile references are separate
durable operations, not one cross-record transaction; deletion is idempotent,
but a crash between those operations may leave reclaimable orphan references.
Applications requiring atomic metadata-plus-reference updates should implement
the SPIs over one transactional database. The shared payload backend must
coordinate owners across all cache and pack adapter instances/processes. The
offline-pack adapter also implements a per-pack FIFO operation coordinator for
callers sharing that adapter instance; cross-instance/process exclusion still
requires a shared durable coordinator at the application storage layer.

This is an opt-in adapter path. Existing cache and offline-pack stores remain
compatible and need not migrate. The shared store does not merge cache
eviction with pack retention: cache policy and offline-pack pinning, quota,
integrity, and lifecycle remain independent.

## Offline tile-pack planning and storage

Offline packs are explicit application actions; planning does not trigger
network requests or reserve storage. `GlobeOfflineTilePackPlanner` enumerates
canonical XYZ tile coordinates for a WGS84 rectangular region and an inclusive
zoom range. Set `west` greater than `east` for a region crossing the
antimeridian. Enumeration is deterministic and guarded by `maxTiles`, so a
large region/zoom combination fails rather than returning a silently truncated
pack. Web Mercator polar clamping follows `GlobeTileMath`.

A plan captures the source identity, attribution, optional license, XYZ/TMS
scheme, region, zoom range, tile list, and optional estimated byte count. Its
manifest intentionally excludes credentials and provider request URLs. Tile
coordinates remain canonical XYZ in the manifest and store; source adapters
convert y to TMS only when issuing provider requests.

`GlobeOfflineTilePackStore` is the persistence boundary for manifests and
encoded tile bytes. Implement it with the application's preferred filesystem,
database, or platform storage. A successful `writeTile` must durably replace
one tile payload as a whole; readers must never observe a partial payload.
Stores that expose `GlobeOfflineTilePackAtomicWriter` make this per-tile
atomicity explicit through `writeTileAtomically`. This is not a transaction
covering every tile in a pack. Delete pack metadata and payloads together.
The storage SPI is provider-neutral: it does not prescribe a filesystem,
database, or platform persistence implementation, and it does not turn
`GlobeMemoryTileCache` into persistent storage.

Stores may additionally implement
`GlobeOfflineTilePackOperationCoordinator`. Its `runExclusive` capability
serializes acquisition, inspection, and deletion for one pack id. A persistent
adapter can back this with a database transaction, OS file lock, or durable
lease to coordinate multiple manager instances and processes. An in-memory
mutex only coordinates callers sharing that adapter instance. The capability
is optional to preserve existing store implementations; without it, the
application remains responsible for coordinating concurrent operations.
Adapters must release their lock after both successful and failed callbacks.

## Offline tile-pack acquisition

`GlobeOfflineTilePackManager` acquires an explicit manifest through an
application-provided `GlobeTileRepository` and `GlobeOfflineTilePackStore`.
It bounds concurrent requests, retries transient failures, emits progress,
supports cooperative cancellation, and enforces optional estimated and actual
byte quotas. Source identity, scheme, and supported zoom range are checked
before acquisition.

Acquisition is resumable without a separate progress database: the manager
checks the store for each planned tile and reuses payloads already present.
Each successful tile payload is written before it is counted as complete.
After interruption or failures, call the manager again with the same manifest
and store to fetch only missing tiles. The store implementation must make
individual tile writes durable/atomic. Use the optional operation coordinator
to serialize deletion with active operations, or coordinate them at the
application level when the store does not provide that capability.

When the store implements `GlobeOfflineTilePackOperationCoordinator`, the
manager holds the per-pack exclusive operation lock for the full acquisition,
including source reads and tile commits. Tile writes use
`GlobeOfflineTilePackAtomicWriter` when available; otherwise the base store's
`writeTile` contract still requires an atomic, durable single-tile replacement.
The manager does not own or dispose the repository, source, or store. It does
not implement HTTP, persistent storage, background execution, or platform
notifications. Cancellation is cooperative; an in-flight source request may
finish before its worker observes the cancellation signal.

## Offline tile-pack integrity and recovery

Manifests may include per-tile digest metadata through
`GlobeOfflineTilePackTileIntegrity`. The algorithm identifier and expected
digest are persisted with the manifest; digest calculation is provided by an
application through `GlobeOfflineTilePackDigest`. Tenun does not select a
cryptographic algorithm or add a crypto dependency.

The acquisition manager verifies existing payloads before reuse and verifies
new downloads before writing them. A corrupt existing payload is treated as
missing and fetched again. A newly fetched payload that fails verification is
retried according to the configured retry policy and is never committed.
Manifests containing checksums require a matching digest implementation.
Inspection can verify checksums when given the same implementation and reports
corrupt tile counts; without a verifier, checksum inspection is not performed.

### Durable operation journal and crash recovery

Stores may additionally implement `GlobeOfflineTilePackJournalStore` to
persist a `GlobeOfflineTilePackJournal` for each acquisition. The journal
records the manifest, operation status, last committed-coordinate checkpoint,
and update time. Adapters must durably replace journal records before
acknowledging `writeJournal`.

The manager writes an in-progress journal before downloading, checkpoints
verified existing payloads and each newly committed tile, then records a
terminal state (`completed`, `incomplete`, or `cancelled`). If the process
stops unexpectedly, the last journal remains in progress. On the next run,
the manager detects a matching non-terminal journal and reconciles it against
the actual tile store: it reads every planned coordinate and verifies any
declared digest before reusing bytes. This repairs the narrow crash window
where a tile commit succeeded but its journal checkpoint did not.

The tile store remains authoritative; journal coordinates are never trusted as
proof that payloads exist. A changed plan starts a fresh journal. If a journal
write fails, acquisition surfaces the persistence error rather than silently
claiming a durable checkpoint. Stores without the optional journal capability
retain the earlier store-driven resume behavior. The lifecycle API can expose
a journal for diagnostics, while callers should use pack inspection to verify
actual availability.

A store may also implement `GlobeOfflineTilePackTileReconciler` when it can
enumerate stored tile keys. After the manager saves the current manifest, it
asks this capability to remove payloads whose coordinates are no longer
referenced by that manifest. This handles pack-id reuse with a changed tile
plan and cleans up unreferenced payloads left by older interrupted operations.
The result reports the number of pruned payloads. The manifest is committed
before pruning, so interruption can leave harmless extra bytes but does not
make the new manifest reference tiles that were deliberately removed. Stores
that cannot enumerate tile keys can omit this optional capability.

The journal SPI does not provide a concrete database, filesystem, encryption,
or cross-process locking implementation. Durable adapters should combine it
with `GlobeOfflineTilePackOperationCoordinator` where operations can run
concurrently. A store's `deletePack` implementation must remove its journal
record together with the manifest and tile payloads.

## Offline tile-pack lifecycle

`GlobeOfflineTilePackLifecycle` lists, inspects, and deletes saved packs. A
store can opt into manifest enumeration by implementing the separate
`GlobeOfflineTilePackCatalog` capability; keeping this optional avoids forcing
existing `GlobeOfflineTilePackStore` adapters to add a listing method.
Inspection checks each manifest coordinate and reports missing/present tile
counts and encoded bytes. It is a point-in-time check and costs one store read
per tile. When supplied with a digest verifier, it also verifies manifest
checksums and reports corrupt payloads separately from missing data.

Deletion delegates to the store so the adapter can remove metadata and payloads
according to its own transaction model. Inspection and deletion use the same
optional per-pack operation coordinator as acquisition. If the store does not
implement that capability, the application must coordinate downloads,
inspection, and deletion itself. Cross-instance/process safety is provided
only when the adapter's coordinator actually spans those instances/processes.

### Offline tile-pack storage quotas and eviction

Applications can enforce a total offline-pack budget with
`GlobeOfflineTilePackLifecycle.evictToQuota`. The operation inventories
persisted payload bytes and removes least-recently-used packs until the budget
is met or no safe candidates remain. It reports bytes before/after, evicted
pack ids, and whether the requested quota was achievable.

Stores opt into persistent pin/access metadata through
`GlobeOfflineTilePackRetentionStore`. Pinned packs are never automatically
evicted. Applications should call `recordAccess` when a pack is actually used;
without an access timestamp, eviction falls back to the manifest creation time.
Stores without this optional capability remain compatible but cannot persist
pin state or accurate LRU ordering.

Pass `protectedPackIds` for packs needed by the current workflow. A store may
also implement `GlobeOfflineTilePackUseRegistry` so active map/rendering
consumers can protect packs from eviction. The lifecycle checks that registry
again while holding the per-pack operation coordinator lock before deletion.
For reliable protection across processes, both capabilities must be backed by
shared durable state. Without a use registry, the application is responsible
for ensuring no active reader holds tile leases. If protected or pinned packs
prevent the quota from being met, eviction stops safely and reports
`quotaMet == false`; it never overrides those protections.

Eviction is pack-granular and uses inspected encoded payload bytes, not
manifest estimates. Inspection is O(total tile count) and quota enforcement is
best-effort across packs rather than one global transaction. The application
should serialize concurrent quota passes and pack creation at a higher level.

### Offline tile-pack scheduling and pause/resume

`GlobeOfflineTilePackManager.download` accepts an optional tile
`priority` callback. Lower integer values are scheduled first; equal-priority
tiles retain their manifest order. This lets applications put viewport-near,
high-resolution, or otherwise urgent tiles ahead of background coverage
without coupling Tenun to a geographic policy or task queue.

Pass a `GlobeOfflineTilePackDownloadControl` to pause, resume, or cancel an
acquisition. Pause is cooperative: an in-flight source request may finish, but
its result is held until resume and is not committed while paused. Cancellation
wakes paused workers. The existing bounded worker count and retry policy remain
in effect.

### Source-level request coordination and retry backoff

Applications can share one `GlobeOfflineTilePackInMemoryRequestCoordinator`
between managers to enforce FIFO request concurrency and minimum start
intervals per source id across multiple packs in the same Dart isolate. The
coordinator is optional; without it, the manager retains its per-download
worker limit. A custom `GlobeOfflineTilePackRequestCoordinator` can integrate
with an application-wide or distributed scheduler.

Pass `requestPolicy` to `download` to provide the current
`GlobeOfflineTilePackRequestPolicy` for a source. The policy can be derived
from connectivity, data saver, battery, user settings, or provider quotas.
The coordinator re-reads the policy before starting queued requests, so a
reduced concurrency limit or changed request interval applies to queued work.
Already-running requests are not interrupted. Different source ids have
independent queues; share the same coordinator instance to coordinate across
managers.

Configure `GlobeOfflineTilePackRetryBackoff` for deterministic exponential
delays between failed attempts. The default delay is zero for compatibility.
The source adapter remains responsible for classifying transient errors,
provider-specific Retry-After handling, jitter, credentials, and actual
network requests. Tenun does not inspect platform connectivity or impose a
global policy unless the application injects and shares a coordinator.

Progress and recovery continue to use the optional durable
`GlobeOfflineTilePackJournalStore`. The journal is checkpointed after each
committed tile; a paused operation remains non-terminal and can resume in the
same process, while a process restart reconciles the journal against actual
stored payloads. Applications should persist their own user-facing queue
metadata (such as task labels, global priority, and retry-after policy) outside
the tile-pack journal. Tenun deliberately does not own a background scheduler,
OS task API, network policy, or cross-pack global concurrency limit.


### Shared payload reconciliation and garbage-collection safety

When persistent cache entries and offline packs share one payload backend,
applications can run `GlobeSharedTilePayloadReconciler` to compare offline-pack
owner references with the durable manifest catalog. The default operation is
a read-only dry run. Its report separates stale references (stored for tiles
outside the manifest), missing references (manifest tiles without a payload
reference), and orphan pack owners (references whose manifest no longer
exists).

Applying a reconciliation removes stale references only for known packs. It
does not fetch missing tiles, modify cache owners, or remove unknown pack
owners by default. Orphan owner removal requires the explicit
`removeOrphanedPackOwners: true` policy. If the pack store also implements
`GlobeOfflineTilePackUseRegistry`, active packs are protected while changes
are applied. Mutations are serialized through the pack operation coordinator.

Removing a reference does not necessarily delete its encoded bytes: the shared
backend must retain bytes while any owner still references them and may reclaim
them only after the final reference is removed. Reconciliation is a point-in-time
inventory, not a global transaction across manifests and payload references.
Durable adapters must provide atomic reference operations and cross-process
coordination; applications should serialize reconciliation against pack
creation/deletion when their adapter cannot do so. Run a dry run, inspect the
report, then explicitly apply an approved cleanup. Cache owners are independent
and are intentionally outside this pack-manifest reconciliation process.


## Decoded image ownership

`GlobeRasterImageCache` decodes repository bytes into Flutter images and
maintains a bounded least-recently-used cache by entry count and decoded pixel
bytes. Concurrent decodes are coalesced. Renderers acquire explicit leases and
must release them when no longer painting; leased images are never disposed
under an active painter, and temporary budget overflow is allowed while every
eviction candidate is leased.

When a requested tile is missing, acquisition walks up the XYZ parent chain and
returns the correct source rectangle within the nearest available ancestor
image. This supports progressive lower-resolution coverage while sharper
children are loading. The decoder is injectable; the default uses Flutter's
image codec.

## Spherical raster mesh rendering

`GlobeRasterTileMeshBuilder` converts one requested XYZ tile and its image
lease into a subdivided spherical mesh. Rows are interpolated in Web Mercator
space and converted back to latitude before projection, avoiding the vertical
stretch caused by linear latitude interpolation. Texture coordinates are
expressed in decoded-image pixels and honor the lease's source rectangle, so
ancestor fallback samples the correct child region.

Each grid cell is split into triangles. Triangles crossing the horizon are
clipped at an interpolated visibility boundary rather than discarded wholesale.
The subdivision count is bounded to keep per-tile CPU and vertex costs
predictable. Increase subdivisions for larger on-screen tiles or stronger
perspective; reduce them for constrained devices.

`GlobeRasterTileCanvasRenderer.paint` draws the mesh using Flutter Canvas
textured vertices and an image shader. It returns the number of painted
triangles. The caller supplies the same projection used by the globe, clips the
canvas to the sphere boundary, schedules tile acquisition, and owns each image
lease. Release leases after the paint lifecycle that uses them.

## Stateful progressive tile layer

`GlobeRasterTileLayer` is the stateful composition layer around the selector,
image cache, and mesh renderer. It accepts an application-owned
`GlobeRasterImageCache` and either a `GlobeCamera` snapshot or a shared
`GlobeCameraController`. For interactive composition, pass the same controller
to both `GlobeRasterTileLayer` and `GlobeChartWidget`; gestures then update one
camera state and both layers repaint from it. Set `GlobeChartConfig.showOcean`
to false and `showBackground` to false on the vector overlay so its geographic
layers remain transparent above the raster basemap. A child can contain vector
or chart overlays.

The layer selects a bounded tile set after layout, loads tiles with a bounded
worker pool, and repaints as each decoded lease arrives. Tiles that remain in
the selected set are reused across camera updates; obsolete leases are released
and late results from superseded requests are discarded and released. A
configurable fallback zoom allows applications to limit ancestor fallback
work. Tile failures can be observed through `onTileError` without coupling the
chart to a logging or notification package.

### Tile source health, retries, and circuit breaking

Wrap a provider adapter with `GlobeResilientRasterTileSource` before creating
`GlobeTileRepository` when shared source-level resilience is needed. The
decorator retries only failures accepted by its
`GlobeTileSourceFailureClassifier`; its default classifier retries
`GlobeTileSourceException` values marked `retryable`. Permanent failures
(such as invalid requests or authorization errors) are surfaced immediately.
The offline pack manager also stops retrying explicitly permanent source
failures and open-circuit rejections.

Adapters should translate provider-specific errors into
`GlobeTileSourceException`, preserving retryability, optional status code,
and an optional `retryAfter` duration. A provider adapter can parse HTTP
Retry-After headers or equivalent SDK metadata, but Tenun does not depend on
HTTP or a particular client. The source retry policy uses the greater of its
local exponential delay and the provider's retry-after hint.

The optional `GlobeTileSourceCircuitBreaker` tracks consecutive retryable
failures. It opens after the configured threshold, rejects requests during its
cooldown, and admits one recovery probe in the half-open state. A successful
probe closes the circuit; a failed probe opens it again. The breaker is
inspectable and can be reset explicitly. Use one breaker per source adapter
instance, or inject a shared breaker when multiple wrappers intentionally
represent the same upstream service.

Source-level retries are separate from offline-pack operation retries. When
the resilient source owns retry timing, configure the pack manager with
`maxRetries: 0` to avoid multiplying retry attempts. Tenun does not infer
which errors are transient, add jitter, inspect connectivity, or silently
retry permanent failures. Applications remain responsible for mapping
provider errors accurately and for deciding when to surface an outage.

The widget never disposes the supplied cache. The application owns the source,
network policy, credentials, cache limits, and cache disposal. The widget owns
only the leases it acquires. Keep `maxTiles`, `maxConcurrentLoads`, and mesh
subdivisions bounded for mobile devices. The current selector is a sampling
estimate, so a future refinement can improve exact edge coverage and
antimeridian handling without changing the source/cache contracts.

The raster layer is an opt-in composable primitive. The optional shared camera
controller and `showOcean` switch preserve source compatibility for existing
applications while allowing raster and vector rendering to follow one camera.

## Planned extensions

1. Improve exact tile coverage, antimeridian seam splitting, and request
   prioritization near the viewport boundary.
2. Add elevation providers, terrain relief, and vertical datum metadata.
3. Add polygon hole rendering and spatial indexing.
4. Add choropleth, heatmap, weather, satellite, and terrain layers.
5. Add picking/hover callbacks and camera inertia.
6. Add an optional high-detail GPU backend without changing public data models.

## Performance rules

- Keep feature and layer data immutable and normalized at ingestion time.
- Keep rendering inside a RepaintBoundary.
- Keep network, decoding, caching, and licensing outside the painter.
- Bound tile count, mesh subdivisions, decoded image bytes, and in-flight work.
- Add spatial indexing and point/arc decimation before targeting very large
  live datasets.
- Respect reduced-motion policy when camera inertia or animated data layers
  are introduced.


## Multi-provider raster source failover

Wrap an ordered list of compatible providers with
`GlobeFailoverRasterTileSource` and pass that wrapper to the existing
`GlobeTileRepository`. The first source is primary; a null tile response or
an error accepted by `shouldFailover` advances to the next provider. The
callback lets an application distinguish transient provider outages from
permanent failures such as invalid credentials or forbidden requests. If every
eligible provider fails, the wrapper throws
`GlobeTileSourceFailoverException` with the individual provider errors.

Every provider must use the same decoded tile pixel size. Zoom ranges may
differ: providers that do not support the requested zoom are skipped. Tile
coordinates remain canonical XYZ in the repository; the wrapper converts y
for each candidate's XYZ/TMS scheme independently. The wrapper advertises the
union of configured zoom ranges so the repository can pass requests to the
provider that supports them.

Attribution and license metadata include all providers in the pool. This is
deliberate: the repository cache is keyed by the pool id, so a cached tile may
have originated from any provider. The wrapper exposes the complete
`attributions` list, `lastSuccessfulSourceId`, and an optional
`onSourceSelected` callback for diagnostics. If an application needs exact
per-tile attribution, it must persist provider provenance alongside its own
cache entries; the current `GlobeTileCache` byte-only contract does not carry
that metadata.

Failover is sequential and request-scoped. It does not silently change
provider credentials, terms, geographic coverage, or licensing policy. Use
provider adapters to enforce their terms and inject a failure predicate that
only retries errors safe to fail over. The wrapper does not add HTTP,
connectivity, circuit-breaker, or retry dependencies. It composes with
application-owned source health/circuit-breaker decorators and leaves cache
lookup and request coalescing in `GlobeTileRepository`.


## Per-tile provider provenance and cache attribution

Use `GlobeTileRepository.getTileWithProvenance` when a map needs to show the
actual provider that supplied a tile. The result contains encoded bytes and an
optional immutable `GlobeTileProvenance` snapshot (provider id, name,
attribution, and license). The original `getTile` method remains available
and returns only bytes for existing callers.

`GlobeFailoverRasterTileSource` implements the optional
`GlobeProvenanceRasterTileSource` capability. It returns the metadata of the
provider that actually supplied the successful bytes, including when a
fallback succeeds. This is request-scoped and safe for concurrent tile loads;
it does not infer provenance from a mutable "last provider" field.

Caches can opt into `GlobeTileProvenanceCache` to persist tile bytes and
provider metadata as one logical entry. `GlobeMemoryTileCache` implements
this capability and accounts its LRU byte budget using encoded bytes only.
Existing `GlobeTileCache` adapters remain source-compatible: the repository
continues to write/read bytes through the original methods, but exact
per-tile attribution cannot survive a cache hit unless the adapter implements
the provenance capability. When migrating a persistent cache, store the
provider id, display name, attribution, and license alongside each tile;
treat older entries without provenance as unknown rather than assigning the
current primary provider retroactively.

The cache key continues to use the configured source or failover-pool id and
canonical XYZ coordinate. Provider provenance is metadata, not part of the
key, so a successful fallback can satisfy later reads without repeating the
request. Applications must still obey each provider's licensing terms for
cached/offline use and should display the cached entry's attribution, not
the failover pool's aggregate attribution, when provenance is available.


### Shared payload integrity, accounting, and garbage collection

Adapters that support `GlobeSharedTilePayloadMaintenanceStore` can expose a
complete payload inventory, owner index, physical-byte reads, and atomic
zero-reference collection. `GlobeSharedTilePayloadMaintenance.audit()`
produces a point-in-time report containing unique physical bytes, bytes counted
per owner reference, unreferenced payload bytes, and per-payload digest and
owner-consistency diagnostics. The digest algorithm is injected by the host;
Tenun does not impose a cryptography dependency.

The audit also compares owner indexes with physical payload inventory, so a
reference to a missing physical payload is reported as inconsistent. The
report is diagnostic rather than a repair instruction: it does not rewrite
references or delete data. Snapshot consistency depends on the adapter.

Garbage collection is a separate operation and defaults to dry-run. Applying
collection delegates to the backend, which must re-check the reference count
atomically with deletion. A preceding audit is never sufficient authorization
to delete a payload because another owner may acquire it after the scan.
Adapters must make reference creation/removal and zero-reference collection
transactionally compatible, and should make collection resumable and
idempotent across process interruption. The optional maximum payload count
bounds each maintenance pass.

### Transactional SQLite offline-pack lifecycle

The SQLite adapter offers two composition levels. Use
`GlobeSqliteOfflineTilePackMetadataStore` when manifest metadata is deliberately
managed separately from the shared payload store. For crash-consistent pack
lifecycle operations, prefer `GlobeSqliteOfflineTilePackStore`, which
implements the optional `GlobeTransactionalOfflineTilePackStore` capability.

The transactional adapter commits manifest replacement and removal of stale
pack-owned references together. A reference is retained only if both its
source identity and canonical XYZ coordinate remain in the new manifest.
Pack deletion removes the manifest and releases all references owned by that
pack in one transaction. A tile write checks membership in the current
manifest and stores the payload plus owner reference in one transaction.
Physical bytes shared with another cache or pack owner are reclaimed only
after the final owner reference is removed.

The SQLite pack adapter acquires a durable per-pack lease across connections
and processes sharing the same supported database file. Monotonic fencing
tokens are checked inside each mutation transaction so a stale operation
cannot commit after takeover. The lease renews during network and journal work;
SQLite write transactions still provide atomic individual state changes. The transaction callbacks are synchronous and never perform
network or decoding work while holding the database write lock. Download,
decode, and digest work must finish before a tile write is committed.


### Durable SQLite offline-pack journal

`GlobeSqliteOfflineTilePackStore` implements the optional
`GlobeOfflineTilePackJournalStore` capability. It persists the journal's
versioned manifest snapshot, status, committed-coordinate checkpoint, and
update timestamp in the same SQLite database as pack metadata and shared tile
payloads. Checkpoints are transactionally replaced and acknowledged only after
commit. The journal table was introduced in schema version 3; schema version 4 adds
the durable lease table. Databases at versions 2 and 3 are migrated in order,
while unknown newer schemas and unknown journal format versions fail closed.

On restart, `GlobeOfflineTilePackManager` reads a matching non-terminal
journal but reconciles every planned tile against the actual pack store and
verifies declared digests before reuse. A journal checkpoint is advisory, not
proof of payload durability. This repairs a crash after a tile payload commit
but before its journal checkpoint. A changed plan starts a fresh journal.

Pack deletion removes journal, manifest, and pack-owned payload references in
one SQLite transaction. If any part fails, the entire deletion rolls back.
The journal remains a local persistence capability; it does not implement an
OS background scheduler or guarantee execution while the application is
suspended.


### Cross-instance offline-pack leases

The SQLite adapter coordinates complete pack operations with durable leases,
not only an adapter-instance mutex. A lease is acquired in a SQLite write
transaction, renewed while the callback runs, and released on completion.
Every mutation inside the operation validates its lease token, monotonically
increasing fencing token, and expiry in the same transaction as the write.
An expired operation is therefore unable to commit after a newer operation
takes ownership.

A later operation automatically reclaims an expired lease. Released lease
rows remain as fencing tombstones, so deleting and recreating a pack id does
not reset its generation. The adapter exposes non-secret lease inspection for
operational diagnostics. Direct mutations also
acquire a lease when they are not already executing in a same-pack leased
operation. Lease rows are independent of manifest rows because downloads
acquire their lease before the first manifest save.

This coordination applies to adapter instances and processes using the same
supported SQLite database file. SQLite WAL is not a distributed lock service
and must not be treated as cross-host consensus or placed on an unsupported
network filesystem. Lease expiry depends on a reasonably synchronized host
wall clock. The package default lease duration is 30 seconds, renewed every
10 seconds; applications can tune duration, renewal, and polling intervals.
