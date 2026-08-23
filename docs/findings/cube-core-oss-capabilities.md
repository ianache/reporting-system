# Cube Core OSS capability evidence

## Runtime identity

- Image: `cubejs/cube:latest`.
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
| Joins/views | `vehicle_activity_view` joins daily activity, trips, and alerts on tenant/unit/day; static fixture below | PARTIAL — modelled, live Cube/Trino verification not run in this task |
| Access policies | `vehicle_activity_view.access_policy` applies a native `securityContext.tenant_id` row filter; application `queryRewrite` remains enforced | PARTIAL — configured, live native-policy request not run in this task |
| Kubernetes deployment | no Kubernetes manifest or deployment test | GAP |
| OpenTelemetry/native observability | Micrometer/Prometheus baseline only | PARTIAL |

No commercial-only dependency was required for the demonstrated path. The
multitenant refresh context is static in this PoC and must be replaced by a
tenant registry before production use.

## Joined-model fixture and native-policy evidence

The representative view exposes one row per `tenant_id`, `unit_id`, and
`activity_date`. Its expected aggregate contract is the result of this Trino
query (the seeded fixture yields A11 = 10.0 km, 3 trips, and 5 alerts):

```sql
SELECT activity.tenant_id, activity.unit_id, activity.activity_date,
       SUM(activity.distance_km) AS total_distance,
       SUM(trips.trip_count) AS trip_count,
       SUM(alerts.alert_count) AS alert_count
FROM iceberg.poc.unit_daily_activity activity
JOIN iceberg.poc.trip_summary trips
  ON activity.tenant_id = trips.tenant_id
 AND activity.unit_id = trips.unit_id
 AND activity.activity_date = trips.activity_date
JOIN iceberg.poc.alert_summary alerts
  ON activity.tenant_id = alerts.tenant_id
 AND activity.unit_id = alerts.unit_id
 AND activity.activity_date = alerts.activity_date
WHERE activity.tenant_id = 'TENANT-A'
GROUP BY 1, 2, 3;
```

When Compose is healthy, verify the model metadata and the existing positive
and conflicting-tenant request using:

```powershell
powershell -File tests/foundation/verify-cube.ps1
```

That command is still application-query-rewrite evidence. The native policy is
configured on `vehicle_activity_view`, but a separate live request against that
view has not been run here; it must not be recorded as a passed infrastructure
test until executed.
