# Deterministic telematics generator

Generates reproducible CSV datasets for the CL2 Reporting PoC.

```powershell
python .\generate.py --seed 20260822 --scale S --output-dir .\out\S
```

Scales:

- `S`: 10 units, 7 days.
- `M`: 1,000 units, 90 days.
- `L`: 10,000 units, 365 days.

The output contains `unit_daily_activity.csv`, `trip_summary.csv`,
`alert_summary.csv`, `silver_location_events.csv` and `manifest.json`.
The manifest records the seed, period and row counts, allowing a benchmark
run to be reproduced exactly. The generated hierarchy uses stable IDs:
`tenant → customer → unit → daily/child records`.

Each location event preserves the loader-compatible `event_timestamp` and also
includes `event_time`: a UTC ISO-8601 timestamp with exactly three fractional
digits. `event_time` is calculated from the supplied seed and the global event
row index, never from wall-clock time, so identical inputs produce identical
millisecond-precision event timestamps.

To load a generated dataset into an isolated Iceberg schema through Trino:

```powershell
python .\load_trino.py --dataset-dir .\out\S --schema benchmark
```

The loader creates or replaces the four benchmark tables in the selected
schema in batches. It does not modify the functional `poc` schema unless that
schema is explicitly supplied.

For an M rehearsal or a nominal-L run on a suitably sized host, use the
preflight procedure below from the repository root. It generates and loads the
selected scale only after checking free disk, then records raw and
pre-aggregation P5 evidence in one results directory.

```powershell
$env:CUBE_TOKEN = '<short-lived Cube JWT>'
$env:CUBEJS_DB_SCHEMA = 'benchmark_m'
docker compose up -d --force-recreate cube-a cube-b cube-refresh-worker
.\tests\performance\run-nominal-l.ps1 -Dataset M -Profile P5

$env:CUBEJS_DB_SCHEMA = 'benchmark_l'
docker compose up -d --force-recreate cube-a cube-b cube-refresh-worker
.\tests\performance\run-nominal-l.ps1 -Dataset L -Profile P5
```

L requires 64 GiB (68,719,476,736 bytes) free on the output volume. The script
fails before generation or loading when that capacity is unavailable; it never
creates substitute or fabricated L evidence. It also refuses to benchmark when
the running Cube schema is not the matching `benchmark_m` or `benchmark_l`.
