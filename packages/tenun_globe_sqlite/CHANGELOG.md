## 0.1.0

- Add transactional SQLite persistence for shared globe tile payloads.
- Add owner-reference management and atomic last-owner reclamation.
- Add payload inventory, integrity-audit support, and transactional garbage collection.
- Add durable reopen, collision, metadata, and cleanup tests.

## Unreleased

- Add a transactional SQLite offline-pack store with atomic manifest replacement and pack deletion.
- Add rollback and shared-owner preservation coverage.

- Add durable SQLite storage for offline tile-pack manifests.
- Migrate the adapter schema to version 2 and validate versioned manifest data.
