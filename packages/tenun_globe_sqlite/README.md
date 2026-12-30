# tenun_globe_sqlite

SQLite persistence adapter for shared globe tile payload contracts in
[Tenun Pro](https://github.com/andalus-ai/tenun_pro).

## Scope

Implements `GlobeSharedTilePayloadStore`,
`GlobeSharedTilePayloadMaintenanceStore`, `GlobeOfflineTilePackMetadataStore`,
and `GlobeTransactionalOfflineTilePackStore`, and
`GlobeOfflineTilePackJournalStore`. It is a separate Dart package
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
reclaimed only when the final owner reference is removed. The adapter also provides durable cross-connection per-pack leases with
renewal and fencing-token validation; see the lease section below.

### Durable acquisition journal and restart recovery

The transactional pack adapter also implements
`GlobeOfflineTilePackJournalStore`. Journal checkpoints are stored in the
same SQLite database and are durably replaced before `writeJournal` returns.
Each record contains the versioned manifest snapshot, operation status,
committed tile coordinates, and UTC update time.

The downloader writes an in-progress checkpoint before acquisition, after
each committed tile, and a terminal status when the operation finishes.
After an unclean process stop, reopen the same database and pass the same
`GlobeSqliteOfflineTilePackStore` to `GlobeOfflineTilePackManager`. The
manager reconciles the journal with actual stored payloads; journal coordinates
are never treated as proof that bytes exist. If a tile commit succeeded just
before a crash but its checkpoint did not, the next run discovers and reuses
the committed payload. A changed plan replaces the stale checkpoint.

Pack deletion removes journal metadata, manifest metadata, and pack-owned
payload references in one SQLite transaction. A failed transaction rolls all
three back. The journal table was introduced in schema version 3. Schema version 4 adds
operation leases; unknown journal formats and newer database schemas fail closed.

### Cross-instance operation leases

`GlobeSqliteOfflineTilePackStore.runExclusive` now acquires a durable
per-pack lease in SQLite before invoking the operation. The lease is visible
to other adapter instances and processes opening the same supported database
file; it is not just an in-memory mutex. A lease is periodically renewed while
the operation runs and released when it completes.

Each acquisition advances a persistent fencing token. Every pack mutation made
inside the leased operation checks the current token and expiry inside its
SQLite write transaction. If an application is suspended or crashes long
enough for its lease to expire, a later operation can take over; the old
operation is then fenced and cannot commit stale tile, manifest, journal, or
reconciliation writes. Expired leases are reclaimed automatically by the next
`runExclusive` call. Released lease rows remain as fencing tombstones, so
deleting and recreating a pack id never resets its generation.
`inspectLease(packId)` reports whether a lease is held or expired and its
fencing generation, without exposing the secret token.

Lease timings can be configured on the adapter:

```dart
final packs = GlobeSqliteOfflineTilePackStore(
  payloads,
  leaseDuration: const Duration(seconds: 30),
  leaseRenewalInterval: const Duration(seconds: 10),
  leasePollInterval: const Duration(milliseconds: 100),
);
```

Direct pack mutation methods also acquire a lease automatically when they are
called outside an existing same-pack leased operation. Use
`runExclusive` around a complete acquisition or lifecycle workflow so network
requests and journal checkpoints are protected by one lease.

This is SQLite coordination for multiple connections/processes using the same
supported local database file, not a distributed lock service. Do not place a
WAL database on an unsupported network filesystem or use this adapter as a
cross-host consensus mechanism. Lease expiry uses the host wall clock; hosts
sharing a database must have a reasonably synchronized clock.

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

This lower-level composition persists manifest writes and tile-reference
writes independently; it does not provide pack-level atomicity. Prefer the
transactional adapter above when crash consistency across manifest replacement
or deletion and owner-reference cleanup is required.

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
- Durable per-pack leases coordinate operation ownership across connections
  sharing the same supported database file; fencing checks reject stale writers.
- SQLite serializes write transactions. A committed operation is durable
  according to SQLite and the host filesystem's guarantees.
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
