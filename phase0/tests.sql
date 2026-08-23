CREATE SCHEMA IF NOT EXISTS iceberg.poc;

CREATE TABLE IF NOT EXISTS iceberg.poc.unit_daily_activity (
    tenant_id VARCHAR,
    unit_id VARCHAR,
    activity_date DATE,
    distance_km DOUBLE
)
WITH (format = 'PARQUET');

DELETE FROM iceberg.poc.unit_daily_activity;

INSERT INTO iceberg.poc.unit_daily_activity VALUES
    ('TENANT-A', 'A11', DATE '2026-08-01', 10.0),
    ('TENANT-A', 'A12', DATE '2026-08-01', 20.0),
    ('TENANT-B', 'B11', DATE '2026-08-01', 99.0);
