# k6 semantic benchmark

The suite measures Cube directly while the reporting HTTP API is still being
implemented. It is intentionally a platform baseline, not the final
end-to-end benchmark.

```powershell
$env:CUBE_TOKEN = '<short-lived Cube JWT>'
$env:PROFILE = 'P1'
k6 run --vus 1 --duration 10s .\tests\performance\k6\semantic-load.js
```

Profiles: `P1` simple aggregate, `P2` multi-dimensional aggregate, `P3`
historical multi-metric unit/date, `P4` unit + trips + alerts and `P5` daily
event-density proxy. Use `VUS=1,10,25,50,100` in controlled runs and
record the k6 summary with the dataset manifest used.

P5 is a proxy because the current semantic model does not expose millisecond
location-event timestamps.

For the generated benchmark schema, start Cube with
`CUBEJS_DB_SCHEMA=benchmark`, use `TENANT_ID=TENANT-001`, and restore the
default `poc` schema after the run.

The reporting API smoke benchmark can be run with a real Keycloak user token:

```powershell
$env:KEYCLOAK_PASSWORD = '<password>'
./tests/performance/measure-reporting-api.ps1 -Requests 20
```

The script resolves the confidential client secret through the authorized
Keycloak admin API, starts the packaged service on port 8091, measures
`POST /api/v1/semantic/query`, and stops the temporary process.
