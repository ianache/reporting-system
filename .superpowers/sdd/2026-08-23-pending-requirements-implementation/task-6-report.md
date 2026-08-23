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
