import csv
import json
import re
from pathlib import Path

from lakehouse.generator.generate import generate


def test_small_scale_is_deterministic_and_preserves_hierarchy(tmp_path: Path):
    first = tmp_path / "first"
    second = tmp_path / "second"

    generate(seed=20260822, scale="S", output_dir=first)
    generate(seed=20260822, scale="S", output_dir=second)

    assert (first / "unit_daily_activity.csv").read_bytes() == (second / "unit_daily_activity.csv").read_bytes()
    assert (first / "silver_location_events.csv").read_bytes() == (second / "silver_location_events.csv").read_bytes()

    manifest = json.loads((first / "manifest.json").read_text())
    assert manifest["scale"] == "S"
    assert manifest["counts"]["units"] == 10
    assert manifest["counts"]["unit_daily_activity"] == 70
    assert manifest["counts"]["silver_location_events"] == 280

    rows = (first / "unit_daily_activity.csv").read_text().splitlines()
    assert all(row.split(",", 1)[0].startswith("TENANT-") for row in rows[1:])


def test_medium_scale_has_one_row_per_unit_day(tmp_path: Path):
    output = tmp_path / "medium"
    generate(seed=7, scale="M", output_dir=output, days=2)

    manifest = json.loads((output / "manifest.json").read_text())
    assert manifest["counts"]["units"] == 1000
    assert manifest["counts"]["unit_daily_activity"] == 2000
    assert manifest["counts"]["trip_summary"] == 2000


def test_location_event_time_is_seeded_and_millisecond_precise(tmp_path: Path):
    output = tmp_path / "timestamps"

    generate(seed=20260822, scale="S", output_dir=output, days=1)

    with (output / "silver_location_events.csv").open(newline="", encoding="utf-8") as handle:
        events = list(csv.DictReader(handle))

    assert events[0]["event_time"] == "2026-01-01T05:37:40.822Z"
    assert events[1]["event_time"] == "2026-01-01T05:37:40.823Z"
    assert all(re.fullmatch(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z", event["event_time"])
               for event in events)
