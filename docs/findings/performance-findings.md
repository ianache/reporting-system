---
title: "Performance findings"
date: 2026-08-22
status: cache-preaggregation-baseline
---

# Performance findings

- The deterministic generator is available under `lakehouse/generator`.
- The generated S dataset was loaded into the isolated `iceberg.benchmark`
  schema: 70 daily rows, 70 trip rows, 70 alert rows and 280 location events.
- Cube was switched temporarily to `benchmark` through `CUBEJS_DB_SCHEMA` and
  restored to `poc` after verification.
- k6 is available locally (`v1.3.0`).
- The k6 suite measures Cube directly for P1, P2, P3, P4 and P5.
- A daily `unit_daily_activity` rollup was added with a dedicated Cube
  refresh worker and the Orchestration API enabled through the `jobs` scope.
- The first pre-aggregation attempt without a worker failed with “No
  pre-aggregation partitions were built”; after triggering a job for the
  tenant context, the job reached `done` and the response reported
  `external=true`.
- Smoke baseline P1, 1 VU, 3 iterations, scale S: 0% errors, average 1.16 s,
  median 0.195 s and P95 2.96 s.
- Smoke baseline P2, 1 VU, 2 iterations: 0% errors and P95 3.36 s.
- Smoke baseline P4, 1 VU, 2 iterations: 0% errors and P95 3.16 s.
- Benchmark-schema smoke P1, `TENANT-001`, 1 VU, 2 iterations: 0% errors and
  P95 8.24 s (cold/cache-warm mixed sample).
- M dataset loaded into `iceberg.benchmark_m`: 90,000 rows each for daily,
  trips and alerts, plus 720,000 location events; load duration was 488.8 s.
- M P1, `TENANT-001`, 1 VU, 2 iterations: 0% errors and P95 3.24 s.
- M P4, `TENANT-001`, 10 VUs for 10 s (30 completed requests), 0% errors and
  P95 7.38 s. This broader Unit+Trips+Alerts query was not covered by the
  daily rollup and had maximum sampled CPU/memory of Cube 343.22%/2.74%,
  Trino 1,201.76%/12.50% and Cube Store 36.62%/0.66%.
- A dedicated `daily_activity_with_trip_alert_rollup` was added for this P4
  shape. It still requires tenant-context refresh and a repeat benchmark before
  claiming an improvement.
- P4 rollup comparison on `benchmark_m`, `TENANT-001`, 10 VUs/10 s: the first
  historical build/serving-mixed run produced 10 requests at P95 15.24 s; after the rollup
  was warm, the repeat produced 1,116 requests, 0% errors and P95 67.84 ms
  (111.29 req/s). The result demonstrates a large warm-serving improvement,
  but it did not isolate refresh-build resources or storage growth and therefore
  is not retained as cold-build evidence.
- `tests/operations/refresh-preaggregations.ps1` now automates the recommended
  tenant-scoped refresh and waits for the selected rollups to reach `done`;
  `-IncludeJoinedRollup` enables the P4 rollup explicitly.
- M P1 served by the pre-aggregation, `TENANT-001`, 1 VU, 2 iterations: 0%
  errors and P95 152.34 ms.
- M P1 served by the pre-aggregation, 10 VUs for 20 s: 1,067 requests,
  0% errors, 53.1 req/s and P95 319.22 ms.
- M P1, 10 VUs for 20 s: 2,202 requests, 0% errors, throughput 109.9 req/s,
  P95 144.59 ms. This is a warm-cache result and is not comparable to the
  cold single-VU sample.
- M P1 warm-cache concurrency: 25 VUs/10 s produced 503 requests at 42.1
  req/s, 0% errors and P95 2.10 s; 50 VUs/10 s produced 1,429 requests at
  139.0 req/s, 0% errors and P95 571.58 ms.
- The first 100-VU run had 2 failed responses out of 1,593 requests (0.12%).
  A repeat after warm-up produced 1,335 requests at 128.5 req/s, 0% errors
  and P95 2.15 s. The initial transient is recorded as an observation, not
  hidden from the evidence.
- Multitenant pre-aggregations require refresh jobs/contexts per tenant; when
  Cube was switched from `benchmark_m` back to `poc`, the functional query
  returned no rows until the `TENANT-A` partition was explicitly built.
- `tests/performance/measure-docker.ps1` captures Docker CPU, memory and network
  samples alongside each k6 run. On `benchmark_m`, `TENANT-001`, P1, 10 VUs for
  20 s with the tenant pre-aggregation available, k6 completed 2,647 requests,
  0% errors and P95 116.95 ms. Maximum observed CPU/memory were: Cube
  379.51%/2.69%, refresh worker 331.84%/2.43%, Cube Store 143.58%/1.09%,
  Trino 9.01%/60.08%, Iceberg REST 0.28%/1.50% and MinIO 0.22%/1.14%.
  These are Docker Desktop samples, so CPU percentages can exceed 100% and
  memory includes the shared Docker VM context. A raw-vs-pre-aggregation
  resource delta remains pending.
- M P3, `TENANT-001`, 10 VUs for 10 s: 66 requests, 0% errors, 6.28 req/s
  and P95 6.47 s. Maximum sampled CPU/memory were Cube 197.63%/4.41%,
  Trino 21.34%/35.35% and Cube Store 46.94%/3.32%.
- M P5, `TENANT-001`, 10 VUs for 10 s: 129 requests, 0% errors, 12.40
  req/s and P95 4.69 s. Maximum sampled CPU/memory were Cube 214.83%/3.62%,
  refresh worker 324.14%/2.90%, Trino 87.75%/35.38% and Cube Store
  51.20%/3.62%.
- P5 is an event-density proxy: the semantic model exposes daily event counts
  but not millisecond-level location-event timestamps. The full P5 latency
  shape and the nominal L dataset (`10k` units/365 days) remain pending.
- M concurrency matrix for P3 (`TENANT-001`, 10 s per run) completed with 0%
  HTTP errors: 1 VU P95 1.78 s/33 requests, 25 VUs P95 2.23 s/148 requests,
  50 VUs P95 7.46 s/138 requests and 100 VUs P95 19.73 s/143 requests.
  The 100-VU run crossed the 10 s latency threshold but did not lose requests.
- M concurrency matrix for P5 (`TENANT-001`, 10 s per run) completed with 0%
  HTTP errors: 1 VU P95 220.43 ms/42 requests, 25 VUs P95 2.30 s/143
  requests, 50 VUs P95 5.93 s/139 requests and 100 VUs P95 14.28 s/170
  requests. The 100-VU run crossed the 10 s latency threshold but did not
  lose requests.
- End-to-end `reporting-service` measurement through
  `POST /api/v1/semantic/query`, 20 sequential requests with a real
  Keycloak token and the `tenants-reporting-service` client: 20/20 HTTP 200,
  average 168.26 ms, P95 97.66 ms, minimum 47.28 ms and maximum 2.17 s.
  The maximum reflects the first cold request; the P95 uses the nearest-rank
  sample and is therefore not directly comparable to the sustained k6 runs.
- Gate 4 evidence is complete for the reproducible M serving scope, including
  post-refresh/warm observations, concurrency 1/10/25/50/100, Docker serving
  resources and the
  end-to-end reporting API. The nominal L run remains blocked by the local
  8.3 GB free-disk limit: its definition expands to 10,000 units, 365 days,
  10.95 million aggregate rows and 29.2 million location events. A larger
  benchmark host or a streaming/object-storage loader is required to close
  that final scale point.
- The restart-under-load gap was retested after adding two Cube replicas
  (`cube-a`/`cube-b`) behind Nginx on the stable `:4000` endpoint. Restarting
  only `cube-a` under 10 VUs for 15 s produced 5,107 requests, 0% errors and
  P95 50.78 ms; the proxy container healthcheck was healthy after startup.

## Reproducible raw/pre-aggregation evidence

`tests/performance/compare-raw-preaggregation.ps1` records one benchmark
directory per requested comparison. Run the raw mode first, then the
pre-aggregation mode against the same `-OutputDirectory`:

```powershell
$env:CUBE_TOKEN = '<short-lived Cube JWT>'
$env:CUBEJS_DB_SCHEMA = 'benchmark_m'
docker compose up -d --force-recreate cube-a cube-b cube-refresh-worker
$result = '.\tests\performance\results\M-P5-<timestamp>'
.\tests\performance\compare-raw-preaggregation.ps1 -QueryMode raw -Dataset M -Profile P5 -OutputDirectory $result
.\tests\performance\compare-raw-preaggregation.ps1 -QueryMode preaggregation -Dataset M -Profile P5 -OutputDirectory $result
```

The directory keeps mode-specific `post-refresh-serving` and `warm-serving`
evidence, including k6 stdout/stderr, Docker serving samples, resource summaries, refresh timing
and `benchmark-metadata.json`. Once both warm-serving modes exist,
`resource-delta.md` compares CPU, memory, network and refresh-duration deltas
by container. The comparison uses one shared comparison ID and rejects mixed
dataset/profile/tenant/query or post-refresh/warm summaries. Network is measured as the
first-to-last RX/TX delta within each run, not as a cumulative Docker maximum.
The refresh duration is captured separately; refresh-phase CPU/memory/network
and pre-aggregation storage growth are not captured, so the harness makes no
cold-build resource or storage-footprint claim.

Before a raw run, the comparison recreates Cube API/refresh-worker services
with `PRE_AGGREGATIONS_ENABLED=false`, which removes the rollup definitions
from the rendered Cube model. Before a pre-aggregation run, it recreates them
with that setting enabled, refreshes the expected rollup (including the joined
P4 rollup), and records the Cube `/load` `external` response marker. A raw run
requires `external=false`; a pre-aggregation run requires `external=true`.
Missing, incompatible, or mismatched metadata produces `UNAVAILABLE` instead
of labeled benchmark evidence.

P5 remains explicitly an event-density proxy: Cube currently exposes daily
`event_count` and `avg_speed`, not location-event `event_time`. The generator
now emits deterministic UTC `event_time` values with millisecond precision for
every location event, but that timestamp is not a public Cube member, so no
claim is made that the current P5 query is `unit + timestamp`.

## Nominal-L procedure and local limitation

`tests/performance/run-nominal-l.ps1` accepts `-Dataset M|L`, checks disk before
generation/loading, and then performs the two-mode comparison. The nominal L
threshold is exactly 68,719,476,736 bytes (64 GiB) free on the result volume.
The local preflight on 2026-08-23 found 16,105,664,512 bytes free, so it failed
before creating, loading, or reporting any L dataset/result. This is an
environment limitation, not an L benchmark result. Run the command below on a
host with at least 64 GiB free on the selected output volume:

```powershell
$env:CUBE_TOKEN = '<short-lived Cube JWT>'
$env:CUBEJS_DB_SCHEMA = 'benchmark_l'
docker compose up -d --force-recreate cube-a cube-b cube-refresh-worker
.\tests\performance\run-nominal-l.ps1 -Dataset L -Profile P5 -OutputDirectory D:\benchmark-results
```
