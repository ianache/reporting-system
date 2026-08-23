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

To load a generated dataset into an isolated Iceberg schema through Trino:

```powershell
python .\load_trino.py --dataset-dir .\out\S --schema benchmark
```

The loader creates or replaces the four benchmark tables in the selected
schema in batches. It does not modify the functional `poc` schema unless that
schema is explicitly supplied.
