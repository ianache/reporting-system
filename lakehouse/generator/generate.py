"""Generate deterministic CL2 telematics datasets for the PoC."""

from __future__ import annotations

import argparse
import csv
import json
import random
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path
from typing import Iterable


@dataclass(frozen=True)
class Scale:
    tenants: int
    customers_per_tenant: int
    units_per_customer: int
    default_days: int
    events_per_unit_day: int


SCALES = {
    "S": Scale(tenants=2, customers_per_tenant=1, units_per_customer=5, default_days=7, events_per_unit_day=4),
    "M": Scale(tenants=5, customers_per_tenant=10, units_per_customer=20, default_days=90, events_per_unit_day=8),
    "L": Scale(tenants=10, customers_per_tenant=20, units_per_customer=50, default_days=365, events_per_unit_day=8),
}

MILLISECONDS_PER_DAY = 24 * 60 * 60 * 1000


def event_time(activity_date: date, seed: int, row_index: int) -> str:
    """Return a reproducible UTC event time without consulting the clock."""
    milliseconds = (seed + row_index) % MILLISECONDS_PER_DAY
    timestamp = datetime.combine(activity_date, time.min, tzinfo=timezone.utc)
    timestamp += timedelta(milliseconds=milliseconds)
    return timestamp.isoformat(timespec="milliseconds").replace("+00:00", "Z")


def generate(seed: int, scale: str, output_dir: Path, days: int | None = None,
             start_date: date = date(2026, 1, 1)) -> dict:
    config = SCALES[scale]
    days = days or config.default_days
    output_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(seed)

    units = list(_units(config))
    daily = []
    trips = []
    alerts = []
    events = []
    event_row_index = 0
    for tenant_id, distributor_id, customer_id, unit_id in units:
        for offset in range(days):
            activity_date = start_date + timedelta(days=offset)
            distance = round(rng.uniform(8.0, 180.0), 2)
            max_speed = round(rng.uniform(55.0, 125.0), 2)
            avg_speed = round(max(20.0, max_speed - rng.uniform(20.0, 55.0)), 2)
            idle_seconds = rng.randint(0, 1800)
            event_count = config.events_per_unit_day
            alert_count = rng.randint(0, 4)
            daily.append({
                "tenant_id": tenant_id, "distributor_id": distributor_id,
                "customer_id": customer_id, "unit_id": unit_id,
                "activity_date": activity_date.isoformat(), "distance_km": distance,
                "max_speed": max_speed, "avg_speed": avg_speed,
                "idle_seconds": idle_seconds, "event_count": event_count,
                "alert_count": alert_count,
            })
            trips.append({
                "tenant_id": tenant_id, "customer_id": customer_id, "unit_id": unit_id,
                "activity_date": activity_date.isoformat(), "trip_count": rng.randint(1, 8),
                "distance_km": distance,
            })
            alerts.append({
                "tenant_id": tenant_id, "customer_id": customer_id, "unit_id": unit_id,
                "activity_date": activity_date.isoformat(), "alert_count": alert_count,
                "alert_type": "SPEEDING" if max_speed > 100 else "IDLE",
            })
            for event_number in range(event_count):
                events.append({
                    "tenant_id": tenant_id, "customer_id": customer_id, "unit_id": unit_id,
                    "event_timestamp": f"{activity_date.isoformat()}T{event_number:02d}:00:00Z",
                    "event_time": event_time(activity_date, seed, event_row_index),
                    "latitude": round(rng.uniform(-12.2, -11.8), 6),
                    "longitude": round(rng.uniform(-77.2, -76.8), 6),
                    "speed": round(rng.uniform(0.0, max_speed), 2),
                    "odometer": round(distance * (offset + 1), 2),
                    "engine_status": "ON" if event_number % 4 else "OFF",
                })
                event_row_index += 1

    _write(output_dir / "unit_daily_activity.csv", daily)
    _write(output_dir / "trip_summary.csv", trips)
    _write(output_dir / "alert_summary.csv", alerts)
    _write(output_dir / "silver_location_events.csv", events)
    manifest = {
        "seed": seed, "scale": scale, "days": days, "start_date": start_date.isoformat(),
        "counts": {"tenants": config.tenants, "customers": config.tenants * config.customers_per_tenant,
                    "units": len(units), "unit_daily_activity": len(daily),
                    "trip_summary": len(trips), "alert_summary": len(alerts),
                    "silver_location_events": len(events)},
    }
    (output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def _units(config: Scale) -> Iterable[tuple[str, str, str, str]]:
    for tenant_number in range(1, config.tenants + 1):
        tenant_id = f"TENANT-{tenant_number:03d}"
        distributor_id = f"DIST-{tenant_number:03d}"
        for customer_number in range(1, config.customers_per_tenant + 1):
            customer_id = f"CUSTOMER-{tenant_number:03d}-{customer_number:03d}"
            for unit_number in range(1, config.units_per_customer + 1):
                unit_id = f"UNIT-{tenant_number:03d}-{customer_number:03d}-{unit_number:03d}"
                yield tenant_id, distributor_id, customer_id, unit_id


def _write(path: Path, rows: list[dict]) -> None:
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=20260822)
    parser.add_argument("--scale", choices=SCALES, default="S")
    parser.add_argument("--days", type=int)
    parser.add_argument("--start-date", type=date.fromisoformat, default=date(2026, 1, 1))
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(generate(args.seed, args.scale, args.output_dir, args.days, args.start_date), indent=2))


if __name__ == "__main__":
    main()
