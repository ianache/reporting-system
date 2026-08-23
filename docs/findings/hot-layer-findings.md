# HOT layer findings

The PoC now includes an optional ClickHouse HOT store with
`hot.recent_location_events`, keyed by tenant, unit and event time. The smoke
test verifies recent-event aggregation and tenant filtering.

`reporting-service` now exposes `POST /api/v1/semantic/query-with-hot`. It
executes the canonical historical query through `SemanticProvider` and a
tenant-scoped average-speed query through ClickHouse, returning both result
sets without merging incompatible grains. HOT failures map to
`STORAGE_UNAVAILABLE`/HTTP 503; the ClickHouse credentials and endpoint are
configurable through `HOT_BASE_URL`, `HOT_USER` and `HOT_PASSWORD`.

The automated verification covers tenant isolation and HOT failure behavior.
The first run was blocked before the HOT assertion because the local Docker
network returned `EAI_AGAIN cubestore` and Cube timed out at 504; the code
compiles and unit tests pass, but the live combined pass must be rerun after
Docker DNS/CubeStore recovery. A production HOT design still must define
freshness, dual-write/replay, consistency, retention and reconciliation.
