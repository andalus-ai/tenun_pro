## 0.1.0

- Add transactional SQLite persistence for shared globe tile payloads.
- Add owner-reference management and atomic last-owner reclamation.
- Add payload inventory, integrity-audit support, and transactional garbage collection.
- Add durable reopen, collision, metadata, and cleanup tests.

## Unreleased

- Add durable SQLite storage for offline tile-pack manifests and schema version 2.
- Add a transactional offline-pack store with atomic manifest replacement, stale-reference cleanup, and deletion.
- Add rollback and shared-owner preservation coverage.
- Add schema v3 durable offline-pack journals with restart-safe checkpoints and atomic deletion.
- Add journal codec validation, v2-to-v3 migration, and reopen/rollback tests.
- Fix recursive pack-operation locking in the core offline-pack manager.
- Add schema v4 durable per-pack leases, renewal, stale-lease takeover, and fencing-token checks across pack mutations.
- Add cross-connection serialization, stale-worker rejection, lease inspection, and v3-to-v4 migration tests.
