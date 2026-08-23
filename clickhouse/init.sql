CREATE DATABASE IF NOT EXISTS hot;

CREATE TABLE IF NOT EXISTS hot.recent_location_events
(
    tenant_id String,
    unit_id String,
    event_time DateTime64(3, 'UTC'),
    latitude Float64,
    longitude Float64,
    speed Float64
)
ENGINE = MergeTree
ORDER BY (tenant_id, unit_id, event_time);

INSERT INTO hot.recent_location_events VALUES
('TENANT-A', 'A11', now64(3, 'UTC') - INTERVAL 10 MINUTE, -12.0464, -77.0428, 42.1),
('TENANT-A', 'A11', now64(3, 'UTC') - INTERVAL 5 MINUTE, -12.0468, -77.0431, 38.4),
('TENANT-A', 'A12', now64(3, 'UTC') - INTERVAL 3 MINUTE, -12.0500, -77.0400, 31.7),
('TENANT-B', 'B11', now64(3, 'UTC') - INTERVAL 2 MINUTE, -12.1000, -77.0500, 44.2);
