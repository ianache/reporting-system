from lakehouse.generator.load_trino import insert_statement, sql_value


def test_sql_values_are_escaped_and_typed():
    assert sql_value("O'Reilly", "string") == "'O''Reilly'"
    assert sql_value("2026-08-01", "date") == "DATE '2026-08-01'"
    assert sql_value("12.5", "double") == "12.5"


def test_insert_statement_is_deterministic():
    sql = insert_statement(
        "iceberg.benchmark.unit_daily_activity",
        ["tenant_id", "activity_date", "distance_km"],
        [["TENANT-001", "2026-08-01", "12.5"]],
        ["string", "date", "double"],
    )
    assert sql == ("INSERT INTO iceberg.benchmark.unit_daily_activity "
                   "(tenant_id, activity_date, distance_km) VALUES "
                   "('TENANT-001', DATE '2026-08-01', 12.5)")
