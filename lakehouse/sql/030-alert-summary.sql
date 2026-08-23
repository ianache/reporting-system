DROP TABLE IF EXISTS iceberg.poc.alert_summary;

CREATE TABLE iceberg.poc.alert_summary (
    tenant_id VARCHAR,
    customer_id VARCHAR,
    unit_id VARCHAR,
    activity_date DATE,
    alert_count BIGINT,
    alert_type VARCHAR
)
WITH (format = 'PARQUET');

DELETE FROM iceberg.poc.alert_summary;

INSERT INTO iceberg.poc.alert_summary VALUES
    ('TENANT-A', 'CUSTOMER-A1', 'A11', DATE '2026-08-01', 5, 'SPEEDING'),
    ('TENANT-A', 'CUSTOMER-A1', 'A11', DATE '2026-08-01', 2, 'HARSH_BRAKING'),
    ('TENANT-A', 'CUSTOMER-A1', 'A12', DATE '2026-08-01', 1, 'IDLE'),
    ('TENANT-A', 'CUSTOMER-A2', 'A21', DATE '2026-08-01', 0, 'IDLE'),
    ('TENANT-B', 'CUSTOMER-B1', 'B11', DATE '2026-08-01', 3, 'SPEEDING');
