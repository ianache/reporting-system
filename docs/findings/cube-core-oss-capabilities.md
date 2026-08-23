# Cube Core OSS capability evidence

## Runtime identity

- Compose laboratory image: `cubejs/cube:latest`; Kubernetes deployment template: the verified Cube 1.7.25 repository digest, with validation rejecting mutable tags.
- Local image digest: `sha256:f1a2ccc2964c4ceeb3da3418cb743c2c5beabace594558018465cdc89ad59977`.
- Runtime version observed in the foundation investigation: Cube/Cube Store
  1.7.25; Trino 483.

## Capability matrix

| Capability | Evidence | Result |
|---|---|---|
| Dimensions/measures | `cube/model/cubes/*.yml`, `/cubejs-api/v1/meta` | PASS |
| Trino/Iceberg source | foundation query and `verify-cube.ps1` | PASS |
| Tenant isolation pattern | `contextToAppId`, `queryRewrite`, negative test | PASS |
| Cache | warm k6 baselines and CubeStore | PASS |
| Pre-aggregations | daily rollup and refresh job reaching `done` | PASS |
| Scheduled refresh worker | `cube-refresh-worker` in Compose | PASS |
| Joins/views | `vehicle_activity_view` joins daily activity/trips to `alert_daily_summary` at tenant/unit/day; executable capability script below | PARTIAL — modelled, live Cube/Trino verification not run in this task |
| Access policies | `vehicle_activity_view.access_policy` applies a native `securityContext.tenant_id` row filter; executable conflicting-tenant query retains application `queryRewrite` defense | PARTIAL — configured, live request not run in this task |
| Kubernetes deployment | versioned template, projected models, metadata readiness, and static/offline validation | PARTIAL â€” live cluster rollout not run |
| OpenTelemetry/native observability | Micrometer/Prometheus baseline only | PARTIAL |

No commercial-only dependency was required for the demonstrated path. The
multitenant refresh context is driven by the shared `REPORTING_TENANT_IDS`
configuration registry; governance of that registry remains an operational
production responsibility.

## Joined-model fixture and native-policy evidence

The representative view exposes one row per `tenant_id`, `unit_id`, and
`activity_date`. `alert_daily_summary` first collapses alert types, so the
seeded A11 fixture has 10.0 km, 3 trips, and 7 alerts without duplicating the
daily activity or trip aggregates:

```sql
WITH alerts AS (
  SELECT tenant_id, customer_id, unit_id, activity_date, SUM(alert_count) AS alert_count
  FROM iceberg.poc.alert_summary
  GROUP BY 1, 2, 3, 4
)
SELECT activity.tenant_id, activity.unit_id, activity.activity_date,
       SUM(activity.distance_km) AS total_distance,
       SUM(trips.trip_count) AS trip_count,
       SUM(alerts.alert_count) AS alert_count
FROM iceberg.poc.unit_daily_activity activity
JOIN iceberg.poc.trip_summary trips
  ON activity.tenant_id = trips.tenant_id
 AND activity.unit_id = trips.unit_id
 AND activity.activity_date = trips.activity_date
JOIN alerts
  ON activity.tenant_id = alerts.tenant_id
 AND activity.unit_id = alerts.unit_id
 AND activity.activity_date = alerts.activity_date
WHERE activity.tenant_id = 'TENANT-A'
GROUP BY 1, 2, 3;
```

When Compose is healthy, execute the joined-view shape and conflicting-tenant
isolation verification using:

```powershell
powershell -File tests/foundation/verify-vehicle-activity-view.ps1
```

The script prints `UNAVAILABLE` and exits `2` when Cube cannot be reached or
does not expose the view. A `PASS` line means both the daily aggregate shape and conflicting
tenant request ran successfully; until then the capability remains `PARTIAL`.
