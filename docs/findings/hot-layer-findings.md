# HOT layer findings

The PoC now includes an optional ClickHouse HOT store with
`hot.recent_location_events`, keyed by tenant, unit and event time. The smoke
test verifies recent-event aggregation and tenant filtering.

`reporting-service` now exposes `POST /api/v1/semantic/query-with-hot`. It
executes the canonical historical query through `SemanticProvider` and a
tenant-scoped average-speed query through ClickHouse, returning both result
sets without merging incompatible grains. The response includes the HOT
observation time, the tenant-scoped `maxOrNull(event_time)` and a `CURRENT`, `STALE`
or `UNAVAILABLE` consistency value. `HOT_MAX_AGE_SECONDS` controls the stale
threshold and defaults to 300 seconds. ClickHouse stores `event_time` as
`DateTime64(3, 'UTC')` and the client retains the reported millisecond
precision. The nullable latest-event query serializes a present value as an explicit
ISO-8601 UTC value, so ClickHouse server/session timezones cannot shift
freshness classification; an empty tenant partition returns null and is
classified as `UNAVAILABLE`.
HOT failures map to `STORAGE_UNAVAILABLE`/HTTP 503; no partial combined result
is returned. The ClickHouse credentials and endpoint are configurable through
`HOT_BASE_URL`, `HOT_USER` and `HOT_PASSWORD`.

The automated verification covers tenant isolation, freshness metadata and HOT
failure behavior. A live run may be blocked by external Keycloak credentials or
local Docker state; those blockers do not relax the assertions.

Freshness is evaluated when the reporting service observes the ClickHouse
result: the result is `CURRENT` when its latest tenant event is within the
configured age, `STALE` when it is older, and `UNAVAILABLE` only when the HOT
store successfully reports no latest event. Transport, HTTP and malformed
timestamp failures remain typed outages and return HTTP 503 instead of an
invented partial response.

Production ingestion must be replay-safe: use a stable event identifier and
idempotent writes (or a deduplication key) so retries and backfills cannot
double-count. Retention must be an explicit tenant-safe policy aligned with
the historical load window; expiring HOT rows is not a historical correction.
Reconciliation must compare counts, latest event time and agreed aggregates
per tenant and time bucket, alert on divergence, and repair from the durable
historical/event source. Historical and HOT data are separate grains and must
remain separate until a caller explicitly performs a documented reconciliation.
