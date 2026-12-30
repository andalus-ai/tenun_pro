## 0.1.0

- Add transactional SQLite persistence for shared globe tile payloads.
- Add owner-reference management and atomic last-owner reclamation.
- Add payload inventory, integrity-audit support, and transactional garbage collection.
- Add durable reopen, collision, metadata, and cleanup tests.

## Unreleased

- Add durable SQLite storage for offline tile-pack manifests and schema version 2.
- Add a transactional offline-pack store with atomic manifest replacement, stale-reference cleanup, and deletion.
- Add rollback and shared-owner preservation coverage.
