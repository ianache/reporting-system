# Operational findings

## Resilience PoC

`tests/operations/verify-resilience.ps1` exercises controlled stop/restart of
Cube and Trino. During the Cube outage the load endpoint returns an observable
HTTP/connection error and recovers after restart. In the current `poc` setup,
the selected Trino query remained available while Trino was stopped,
demonstrating that Cube cache/pre-aggregation can shield a read path; this is
recorded as an observation, not proof that every uncached query is resilient.

The service exposes `POST /api/v1/semantic/query`; Cube/engine failures are
mapped to `QUERY_ENGINE_UNAVAILABLE` by `ApiErrorHandler` with HTTP 503. The
endpoint is secured by the validated Keycloak JWT and uses its trusted
`tenant_id` claim. HTTP verification with a real Keycloak token confirmed the
503 response when Cube was stopped.

Invalid datasets, missing tenant scope and unsupported semantic members are
mapped to `INVALID_SEMANTIC_QUERY` with HTTP 400 rather than an opaque 500.

`tests/operations/verify-storage-resilience.ps1` covers MinIO separately. With
MinIO stopped, a direct Trino read of Iceberg remained queued rather than
returning false data; after MinIO restart, the platform recovered. The client
now applies a 15-second request timeout, maps timeout failures to
`QUERY_TIMEOUT` (HTTP 504), and maps recognizable Trino/Iceberg/S3 failures to
`STORAGE_UNAVAILABLE` (HTTP 503).

`tests/operations/verify-restart-under-load.ps1` exercises Cube restart during
a short 10-VU load. It records the k6 output for transient errors and confirms
the load process recovers; a longer recovery SLO campaign remains part of the
production-readiness work.

The original single-Cube 10-VU/15-second restart run produced 2,795 requests:
282 successful responses and 2,513 transient failures (89.91% observed error
rate). This gap was addressed in Compose with two Cube replicas (`cube-a` and
`cube-b`) behind an Nginx proxy with failover and healthcheck.

The repeat run restarted only `cube-a` during the same 10-VU load and produced
5,107 requests, 0 transient failures, 100% successful checks and P95 50.78 ms.
This validates availability preservation for a single-replica restart in the
local HA topology; it is not yet a multi-node production deployment test.

`HttpCubeClient` still retries connection failures up to three attempts with
bounded backoff, providing a second client-side protection layer behind the
availability-preserving proxy.
