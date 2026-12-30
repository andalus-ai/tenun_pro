# tenun_globe_sqlite

SQLite persistence adapter for shared globe tile payload contracts in
[Tenun Pro](https://github.com/andalus-ai/tenun_pro).

## Scope

Implements `GlobeSharedTilePayloadStore`,
`GlobeSharedTilePayloadMaintenanceStore`, `GlobeOfflineTilePackMetadataStore`,
and `GlobeTransactionalOfflineTilePackStore`. It is a separate Dart package
inside this repository; the root `tenun_pro` package does not depend on it.

## Installation

Because this adapter currently lives as a package within the Tenun Pro
repository, consume it through a Git dependency with the package subdirectory:

```yaml
dependencies:
  tenun_globe_sqlite:
    git:
      url: https://github.com/andalus-ai/tenun_pro.git
      path: packages/tenun_globe_sqlite
```

The adapter pins the Tenun Pro source revision that introduced the shared
payload SPI. Update that pin when consuming a later compatible Tenun Pro
release.

## Transactional offline-pack lifecycle

For applications that need pack-level crash consistency, use the concrete
`GlobeSqliteOfflineTilePackStore` rather than composing the metadata and payload
adapters independently:

```dart
final payloads = GlobeSqliteTilePayloadStore.open('/data/tiles.sqlite');
final packs = GlobeSqliteOfflineTilePackStore(payloads);
```

It implements `GlobeTransactionalOfflineTilePackStore`. Manifest replacement
and removal of stale pack-owned references commit in one `BEGIN IMMEDIATE`
transaction. Pack deletion removes the manifest and releases all pack-owned
references in one transaction. Tile writes validate the current manifest and
write the encoded payload/reference in one transaction. Shared payloads are
reclaimed only when the final owner reference is removed. The adapter also
provides in-process FIFO pack coordination; SQLite serializes write
transactions across connections/processes.

The lower-level `GlobeSqliteOfflineTilePackMetadataStore` remains available
when callers intentionally compose metadata and payload SPIs themselves, but
that composition does not provide pack-level atomicity.

## Offline pack metadata

`GlobeSqliteOfflineTilePackMetadataStore(payloadStore)` persists complete
offline-pack manifests in the same SQLite database as shared tile payloads.
It preserves source identity, attribution/license, XYZ/TMS scheme, WGS84
region, zoom range, canonical XYZ tile coordinates, size estimate, and UTC
creation time. Manifest JSON has its own format version and is validated when
read; malformed or unknown formats fail closed. Saving/replacing one manifest
is transactional and listing is deterministic.

Compose it with the shared-payload pack adapter:

```dart
final metadata = GlobeSqliteOfflineTilePackMetadataStore(payloadStore);
final packs = GlobeSharedPayloadOfflineTilePackStore(
  metadata: metadata,
  payloads: payloadStore,
);
```

Manifest writes and each tile-reference write are individually durable. The
existing pack SPI spans manifest and payload-reference operations, so a whole
pack save/delete is not one SQLite transaction. On interruption, use
`GlobeSharedTilePayloadReconciler` to identify orphaned references or missing
references and repair according to application policy; do not treat a
manifest as proof that every tile payload exists.

## Usage

```dart
import 'package:tenun_globe_sqlite/tenun_globe_sqlite.dart';
import 'package:tenun_pro/tenun_pro.dart';

final payloadStore =
    GlobeSqliteTilePayloadStore.open('/data/tiles.sqlite');
final cacheStore = GlobeSharedPayloadTileCacheStore(payloads: payloadStore);

// Also supply payloadStore to GlobeSharedPayloadOfflineTilePackStore.
// Close payloadStore when its owning feature/application shuts down.
```

The database file's parent directory must already exist. The default opener
enables foreign keys, WAL journaling, FULL synchronous durability, and a
5-second busy timeout.

## Transaction guarantees

- One physical BLOB row exists per payload key; owners have independent rows.
- A key collision with different bytes is rejected.
- Reference insertion/metadata replacement is one `BEGIN IMMEDIATE` transaction.
- Reference removal and last-owner payload reclamation are atomic.
- Garbage collection rechecks zero owners and deletes in the same transaction.
- SQLite serializes writers across connections. A committed operation is
  durable according to SQLite and the host filesystem's guarantees.
- Schema version uses `PRAGMA user_version`; unknown newer versions fail closed.

Audit enumeration is diagnostic rather than a single snapshot. Collection itself
is transactional.

## Runtime considerations

The adapter calls synchronous `package:sqlite3` APIs. Keep it off a latency-
sensitive Flutter UI isolate by hosting it in a worker isolate. Do not share a
Database object across isolates.

This release targets native file databases. The sqlite3 package supports
WebAssembly too, but web hosts must provide their WASM module and virtual
filesystem and should use a dedicated web opener.

## Validation

From this directory:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
flutter test
```
