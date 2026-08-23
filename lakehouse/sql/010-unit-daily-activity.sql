DELETE FROM iceberg.poc.unit_daily_activity;

INSERT INTO iceberg.poc.unit_daily_activity VALUES
    ('TENANT-A', 'DIST-A', 'CUSTOMER-A1', 'A11', DATE '2026-08-01', 10.0, 80.0, 45.0, 120, 12, 1),
    ('TENANT-A', 'DIST-A', 'CUSTOMER-A1', 'A12', DATE '2026-08-01', 20.0, 90.0, 50.0, 60, 20, 2),
    ('TENANT-A', 'DIST-A', 'CUSTOMER-A2', 'A21', DATE '2026-08-01', 30.0, 70.0, 40.0, 90, 15, 0),
    ('TENANT-B', 'DIST-B', 'CUSTOMER-B1', 'B11', DATE '2026-08-01', 99.0, 110.0, 65.0, 30, 99, 3);
