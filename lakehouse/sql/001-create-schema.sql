CREATE SCHEMA IF NOT EXISTS iceberg.poc;

CREATE TABLE IF NOT EXISTS iceberg.poc.unit_daily_activity (
    tenant_id VARCHAR,
    distributor_id VARCHAR,
    customer_id VARCHAR,
    unit_id VARCHAR,
    activity_date DATE,
    distance_km DOUBLE,
    max_speed DOUBLE,
    avg_speed DOUBLE,
    idle_seconds BIGINT,
    event_count BIGINT,
    alert_count BIGINT
)
WITH (format = 'PARQUET');
