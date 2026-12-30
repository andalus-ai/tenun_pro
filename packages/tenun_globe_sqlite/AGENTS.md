# tenun_globe_sqlite package guidance

## Ownership and boundaries
- This nested directory is an independently versioned Dart package.
- It owns the SQLite adapter for Tenun Pro's shared globe payload SPI.
- The root `tenun_pro` package must never depend on this adapter or on SQLite.
- Depend only on the public `tenun_pro` API and `sqlite3`; do not import root-package
  implementation files by relative path.

## Persistence invariants
- Keep payload bytes deduplicated by payload key.
- Keep provenance and schema metadata on owner references.
- Reject same-key/different-byte writes.
- Make reference replacement, owner removal, last-reference reclamation, and
  zero-reference garbage collection transactional.
- Never delete based only on a stale audit result.
- Version schema changes and fail closed on a newer unknown schema.
- Keep manifest serialization format-versioned and validate decoded manifests.
- Keep manifest metadata and shared tile bytes in the same database when composing the offline-pack adapter.
- Prefer `GlobeSqliteOfflineTilePackStore` for pack-level atomic manifest replacement, stale-reference cleanup, and deletion.
- Keep transaction callbacks synchronous; never await while holding the SQLite write transaction.
- Preserve shared payloads until the final owner reference is released.
- Persist offline-pack acquisition journals and operation leases in the same SQLite database.
- Acquire per-pack leases transactionally, renew them while operations run, and
  keep monotonically increasing fencing tokens across release/reacquisition.
- Validate lease token, fencing generation, and expiry inside every leased
  mutation transaction; expired workers must not commit after takeover.
- Keep lease rows independent of manifest rows because acquisition begins
  before the manager persists a new manifest; retain released rows as fencing
  tombstones so pack-id reuse cannot reset the generation.
- Treat SQLite leases as same-database coordination, not distributed locking.
- Keep journal records versioned and validate the embedded manifest, status,
  timestamps, and checkpoint coordinates on read.
- Delete journal metadata, manifest metadata, and pack-owned references in
  one transaction.
- Preserve crash consistency through SQLite transactions and documented
  durability settings.

## Validation
Run package-local `flutter pub get`, `dart format --output=none
--set-exit-if-changed .`, `dart analyze --fatal-infos`, and `flutter test`.
