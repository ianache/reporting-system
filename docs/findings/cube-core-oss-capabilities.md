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
| Joins/views | not exercised in this PoC slice | GAP |
| Access policies | enforced through application/Cube rewrite; native policy matrix not tested | PARTIAL |
| Kubernetes deployment | no Kubernetes manifest or deployment test | GAP |
| OpenTelemetry/native observability | Micrometer/Prometheus baseline only | PARTIAL |

No commercial-only dependency was required for the demonstrated path. The
multitenant refresh context is static in this PoC and must be replaced by a
tenant registry before production use.
