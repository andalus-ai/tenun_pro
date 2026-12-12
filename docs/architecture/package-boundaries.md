# Tenun Pro package boundaries

## Responsibility
`tenun_pro` owns commercial chart families and commercial-only capabilities, including financial visualization and enterprise analytics. It composes the public Tenun API rather than replacing it.

## Allowed dependency graph
```
Application -> tenun_pro -> tenun -> tenun_core
                         -> tenun_core
```

Neither `tenun` nor `tenun_core` may depend on Pro.

## Ownership
- Financial and advanced enterprise chart implementations.
- Commercial chart registration bundles and focused section entrypoints.
- License and entitlement policy for Pro-only features.
- Commercial-only advanced interaction and export services.
- Catalog metadata describing Pro sections and their capabilities.

## Reuse policy
Use existing core chart primitives and public APIs. If a shared primitive is missing, first establish whether it is genuinely tier-neutral; move it to Core only with tests and a migration plan. Never copy a core implementation to bypass an API gap.

## Publishing policy
The package manifest must use resolvable hosted package dependencies. Local path overrides are development conveniences and must not be published. CI should validate the package using normal dependency resolution.
