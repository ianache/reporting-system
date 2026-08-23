"""Load generated CSV datasets into an isolated Iceberg schema through Trino."""

from __future__ import annotations

import argparse
import csv
import json
import urllib.parse
import urllib.request
from pathlib import Path


TABLES = {
    "unit_daily_activity": {
        "columns": ["tenant_id", "distributor_id", "customer_id", "unit_id", "activity_date",
                     "distance_km", "max_speed", "avg_speed", "idle_seconds", "event_count", "alert_count"],
        "types": ["string", "string", "string", "string", "date", "double", "double", "double", "bigint", "bigint", "bigint"],
        "create": """CREATE TABLE IF NOT EXISTS {table} (
            tenant_id VARCHAR, distributor_id VARCHAR, customer_id VARCHAR, unit_id VARCHAR,
            activity_date DATE, distance_km DOUBLE, max_speed DOUBLE, avg_speed DOUBLE,
            idle_seconds BIGINT, event_count BIGINT, alert_count BIGINT
        ) WITH (format = 'PARQUET')""",
    },
    "trip_summary": {
        "columns": ["tenant_id", "customer_id", "unit_id", "activity_date", "trip_count", "distance_km"],
        "types": ["string", "string", "string", "date", "bigint", "double"],
        "create": """CREATE TABLE IF NOT EXISTS {table} (
            tenant_id VARCHAR, customer_id VARCHAR, unit_id VARCHAR, activity_date DATE,
            trip_count BIGINT, distance_km DOUBLE
        ) WITH (format = 'PARQUET')""",
    },
    "alert_summary": {
        "columns": ["tenant_id", "customer_id", "unit_id", "activity_date", "alert_count", "alert_type"],
        "types": ["string", "string", "string", "date", "bigint", "string"],
        "create": """CREATE TABLE IF NOT EXISTS {table} (
            tenant_id VARCHAR, customer_id VARCHAR, unit_id VARCHAR, activity_date DATE,
            alert_count BIGINT, alert_type VARCHAR
        ) WITH (format = 'PARQUET')""",
    },
    "silver_location_events": {
        "columns": ["tenant_id", "customer_id", "unit_id", "event_timestamp", "latitude", "longitude", "speed", "odometer", "engine_status"],
        "types": ["string", "string", "string", "string", "double", "double", "double", "double", "string"],
        "create": """CREATE TABLE IF NOT EXISTS {table} (
            tenant_id VARCHAR, customer_id VARCHAR, unit_id VARCHAR, event_timestamp VARCHAR,
            latitude DOUBLE, longitude DOUBLE, speed DOUBLE, odometer DOUBLE, engine_status VARCHAR
        ) WITH (format = 'PARQUET')""",
    },
}


def sql_value(value: str, value_type: str) -> str:
    if value_type == "string":
        return "'" + value.replace("'", "''") + "'"
    if value_type == "date":
        return f"DATE '{value}'"
    if value_type in {"double", "bigint"}:
        return str(value)
    raise ValueError(f"Unsupported SQL value type: {value_type}")


def insert_statement(table: str, columns: list[str], rows: list[list[str]], types: list[str]) -> str:
    values = ", ".join("(" + ", ".join(sql_value(value, value_type) for value, value_type in zip(row, types)) + ")" for row in rows)
    return f"INSERT INTO {table} ({', '.join(columns)}) VALUES {values}"


class Trino:
    def __init__(self, base_url: str, user: str = "benchmark-loader"):
        self.base_url = base_url.rstrip("/")
        self.user = user

    def execute(self, sql: str) -> None:
        request = urllib.request.Request(
            f"{self.base_url}/v1/statement", data=sql.encode(), method="POST",
            headers={"X-Trino-User": self.user, "Content-Type": "text/plain"},
        )
        response = json.loads(urllib.request.urlopen(request).read())
        while response.get("nextUri"):
            response = json.loads(urllib.request.urlopen(response["nextUri"]).read())
        if response.get("error"):
            raise RuntimeError(response["error"].get("message", "Trino statement failed"))


def load(dataset_dir: Path, schema: str, trino_url: str, batch_size: int, replace: bool) -> dict:
    trino = Trino(trino_url)
    trino.execute(f"CREATE SCHEMA IF NOT EXISTS iceberg.{schema}")
    manifest = json.loads((dataset_dir / "manifest.json").read_text(encoding="utf-8"))
    loaded = {}
    for name, spec in TABLES.items():
        table = f"iceberg.{schema}.{name}"
        trino.execute(spec["create"].format(table=table))
        if replace:
            trino.execute(f"DELETE FROM {table}")
        count = 0
        with (dataset_dir / f"{name}.csv").open(encoding="utf-8", newline="") as handle:
            reader = csv.DictReader(handle)
            batch = []
            for row in reader:
                batch.append([row[column] for column in spec["columns"]])
                if len(batch) >= batch_size:
                    trino.execute(insert_statement(table, spec["columns"], batch, spec["types"]))
                    count += len(batch)
                    batch = []
            if batch:
                trino.execute(insert_statement(table, spec["columns"], batch, spec["types"]))
                count += len(batch)
        loaded[name] = count
    return {"schema": schema, "manifest": manifest, "loaded": loaded}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset-dir", type=Path, required=True)
    parser.add_argument("--schema", default="benchmark")
    parser.add_argument("--trino-url", default="http://localhost:8080")
    parser.add_argument("--batch-size", type=int, default=500)
    parser.add_argument("--no-replace", action="store_true")
    args = parser.parse_args()
    print(json.dumps(load(args.dataset_dir, args.schema, args.trino_url, args.batch_size, not args.no_replace), indent=2))


if __name__ == "__main__":
    main()
