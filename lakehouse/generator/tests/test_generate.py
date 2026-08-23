import json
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
