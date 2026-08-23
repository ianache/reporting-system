# AI readiness findings

## Fixture coverage

`tests/evaluation/semantic-evaluation.json` is a versioned, deterministic
evaluation fixture. It covers semantic dataset selection, metric/dimension
selection, date filtering, tenant-scoped output, and the invalid-member error
contract. `tests/evaluation/run-semantic-evaluation.ps1 -ValidateFixture`
validates the required case shape without credentials or a running service.

This is fixture coverage, not a claim that an AI system or the live semantic
endpoint has passed evaluation.

## Live execution status

Live evaluation calls `POST /api/v1/semantic/query` using `REPORTING_TOKEN`
and optional `REPORTING_BASE_URL` (default `http://localhost:8090`). It checks
only expectations declared in each case: response members, tenant values, and
expected error code. It does not print the authorization value.

At this evidence audit, no supplied token and reachable reporting service were
available for a live run. The runner exits `2` and reports `UNAVAILABLE` when
the token is absent or the endpoint cannot be reached; it cannot report PASS
for an unavailable live evaluation. A reachable response that violates a
semantic fixture assertion reports `FAIL` and exits `1`, while expected API
error contracts remain explicit PASS cases. Therefore AI readiness remains a
PoC-level, fixture-backed capability and is not production-readiness evidence.

## Re-run

```powershell
$env:REPORTING_TOKEN = '<short-lived validated JWT>'
$env:REPORTING_BASE_URL = 'http://localhost:8090'
powershell -File tests/evaluation/run-semantic-evaluation.ps1
```
