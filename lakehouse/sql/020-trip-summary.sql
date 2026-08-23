CREATE TABLE IF NOT EXISTS iceberg.poc.trip_summary (
    tenant_id VARCHAR,
    customer_id VARCHAR,
    unit_id VARCHAR,
    activity_date DATE,
    trip_count BIGINT,
    distance_km DOUBLE
)
WITH (format = 'PARQUET');

DELETE FROM iceberg.poc.trip_summary;

INSERT INTO iceberg.poc.trip_summary VALUES
    ('TENANT-A', 'CUSTOMER-A1', 'A11', DATE '2026-08-01', 3, 10.0),
    ('TENANT-A', 'CUSTOMER-A1', 'A12', DATE '2026-08-01', 2, 20.0),
    ('TENANT-A', 'CUSTOMER-A2', 'A21', DATE '2026-08-01', 4, 30.0),
    ('TENANT-B', 'CUSTOMER-B1', 'B11', DATE '2026-08-01', 1, 99.0);
