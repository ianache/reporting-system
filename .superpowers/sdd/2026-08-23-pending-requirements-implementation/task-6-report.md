# Task 6 report — P5, raw/pre-aggregation comparison and nominal-L procedure

## Delivered

- Added deterministic, UTC, millisecond-precision `event_time` to generated
  location events. It is calculated from the seed and global event-row index;
  the existing loader-compatible `event_timestamp` remains unchanged.
- Added raw/pre-aggregation automation. A shared result directory retains
  mode/run labels, k6 stdout/stderr, Docker samples, refresh duration,
  per-container resource summaries and a warm-serving raw/pre-aggregation
  CPU, memory, network and refresh-duration delta table.
- Added an M/L runner that checks disk before generating or loading. L requires
  exactly 68,719,476,736 bytes (64 GiB) free and cannot emit substitute output.
  The runner also rejects a benchmark whose Cube schema does not match the
  loaded dataset schema.
- Marked P5 explicitly as the currently supported event-density proxy; the
  generator timestamp is not exposed by the existing Cube model.

## TDD and verification evidence

1. RED: the new generator contract test failed as expected with
   `KeyError: 'event_time'` (2 passed, 1 failed) before the generator change.
2. RED environment check: the required `pwsh -File
   tests/performance/run-nominal-l.ps1 -WhatIf` command could not start because
   `pwsh` is not installed. Windows PowerShell was used for the equivalent
   preflight/static checks.
3. GREEN: `python -m pytest lakehouse/generator/tests -q` completed with
   `5 passed`.
4. Windows PowerShell parsed all three performance scripts without syntax
   errors; `node --check tests/performance/k6/semantic-load.js`,
   `docker compose config --quiet`, and `git diff --check` all passed.
   `mvn test` also completed with 33 tests and zero failures/errors.
5. `run-nominal-l.ps1 -Dataset M -WhatIf` passed its 8 GiB disk preflight.
   `run-nominal-l.ps1 -WhatIf` for L failed before writes with the exact
   capacity message: 68,719,476,736 required bytes and 15,896,465,408 available
   bytes.
6. The live M/P5 comparison was not run: k6 and Docker are installed and the
   Docker daemon is reachable, but `CUBE_TOKEN` is absent. The comparison
   stopped at its credential preflight before creating a results directory.
   This report does not claim an M raw/pre-aggregation result.

## Commit

`perf: automate raw preaggregation and nominal-L evidence`

## Fix round 1

- `QueryMode` now controls Cube's rendered model: Compose passes
  `PRE_AGGREGATIONS_ENABLED` to both API replicas and the refresh worker, and
  the Cube YAML conditionally includes rollups. The comparison recreates Cube
  in raw mode with rollups disabled, or in pre-aggregation mode with rollups
  enabled, refreshes the expected rollup, and includes the P4 joined rollup.
- k6 requires Cube's `external` response marker for every measured response.
  Raw requires `external=false`; pre-aggregation requires `external=true`.
  Missing or mismatched metadata stops the run as `UNAVAILABLE` before a
  resource summary can be written.
- Summaries include a shared comparison ID, dataset/profile/tenant/query
  identity, mode/run label, verified `external` state, and expected rollup.
  Resource deltas reject incompatible or incomplete raw/pre-aggregation sets.
- Docker network accounting now records first and last RX/TX samples and their
  per-run deltas for each container.
- Added `tests/performance/test_performance_contract.py` and
  `verify-performance-contract.ps1`. They exercise mode environment
  propagation, metadata rejection, RX/TX delta calculation, cold/warm identity
  compatibility, PowerShell parsing, Compose propagation in both states, and
  k6 syntax.
- Fix-round verification: the focused generator/performance suite completed
  with 10 passing tests and the static contract checker passed. The live
  comparison still exits before touching Cube state when `CUBE_TOKEN` is
  absent. The L preflight remained an honest failure: 68,719,476,736 required
  bytes versus 16,105,664,512 available bytes.
- The mode metadata now also stores observed `external=true` and
  `external=false` response counts. A summary without at least one observation
  of the expected signal is rejected as `UNAVAILABLE`; it cannot pass by merely
  restating the requested mode.

## Fix round 2

- Every allowed semantic profile now maps to a compatible expected rollup. P2
  and P4 use the joined daily activity/trip/daily-alert rollup; it now includes
  P2's `max_speed`, `avg_speed`, and `idle_seconds` measures. Their k6 query
  uses `alert_daily_summary.alert_count`, the same daily-grain alert measure
  present in that rollup.
- Pre-aggregation evidence is now independent of `expected_rollup`. For every
  measured Cube response, k6 inspects the response's `usedPreAggregations`
  query-plan field and validates the actual named rollup (or target table)
  against the expected rollup. It emits the concrete observed name with the
  measured request identifier; `measure-docker` captures that evidence in both
  the Cube mode metadata and resource summary. Missing, mismatched, or
  self-reported-only evidence is `UNAVAILABLE`, so no comparison delta is
  produced.
- Raw runs likewise require an observed empty `usedPreAggregations` plan.
  Existing per-container first/last RX/TX run deltas and comparison identity,
  dataset/profile/tenant/query, and cold/warm compatibility validation remain
  in effect.
- TDD: the new contract initially showed that pre-aggregation metadata could
  pass without an observed rollup and that P2 had no mapping. The final focused
  contracts include rejection of self-reported-only metadata, acceptance only
  of a concrete observed signal, all-profile rollup mapping, P2 rollup measure
  coverage, Compose mode propagation, PowerShell parsing, and k6 syntax.
- Verification: `python -m pytest lakehouse/generator/tests
  tests/performance/test_performance_contract.py -q` completed with 14 passed;
  `verify-performance-contract.ps1`, `git diff --check`, and k6 Node syntax
  passed; `mvn test` completed with 33 tests and no failures/errors. A real
  comparison remains unavailable without `CUBE_TOKEN` and exits before Cube
  state or results are changed. The L preflight stayed honest: 68,719,476,736
  required bytes versus 15,868,325,888 available bytes; no L data was
  generated or loaded.
