# Production reporting deployment runbook

> **Deployment-template evidence only.** These manifests and commands have not
> yet been executed against a Kubernetes cluster. Capture the evidence described
> below during the first cluster deployment before treating them as production
> operational evidence.

## Apply and verify

Create a real `reporting-secrets` Secret from the example without committing it,
replace `REPLACE_WITH_VERSION` and the `*.platform.svc.cluster.local` targets,
then apply in order:

```powershell
Copy-Item k8s/secret.example.yaml k8s/secret.yaml
# Replace every REPLACE_WITH_* value in k8s/secret.yaml; do not commit it.
kubectl apply -f k8s/namespace.yaml
kubectl -n cl2-reporting apply -f k8s/secret.yaml
kubectl apply -f k8s/configmap.yaml -f k8s/cube.yaml -f k8s/cube-refresh-worker.yaml -f k8s/nginx.yaml -f k8s/reporting-service.yaml -f k8s/observability.yaml
kubectl -n cl2-reporting rollout status deploy/cube deploy/cube-nginx deploy/cube-refresh-worker deploy/reporting-service deploy/observability
kubectl -n cl2-reporting get pods,svc
kubectl -n cl2-reporting port-forward svc/cube 4000:4000
```

From a second terminal, check `http://localhost:4000/healthz`; check the API at
`/actuator/health`; and check Prometheus at `http://localhost:9090/-/ready` via
`kubectl port-forward svc/prometheus 9090:9090`. Readiness keeps unready pods
out of Services; liveness restarts pods that stop serving their health endpoint.

## Tenant refresh and replica maintenance

Set `REPORTING_TENANT_IDS` and `CUBE_TENANT_IDS` to the approved comma-separated
tenant registry in `reporting-config`, apply it, then restart only the refresh
worker:

```powershell
kubectl -n cl2-reporting rollout restart deploy/cube-refresh-worker
kubectl -n cl2-reporting rollout status deploy/cube-refresh-worker
kubectl -n cl2-reporting logs deploy/cube-refresh-worker --since=15m
```

To restart one Cube replica without dropping the proxy endpoint, delete one pod
and wait for its replacement to become ready:

```powershell
kubectl -n cl2-reporting get pods -l app=cube
kubectl -n cl2-reporting delete pod <one-cube-pod>
kubectl -n cl2-reporting wait --for=condition=Ready pod -l app=cube --timeout=180s
```

## Rollout and rollback

For an image or configuration release, record the change reference, apply it,
and watch the rollout. If readiness, tenant isolation, or query errors regress,
undo immediately and preserve the failed revision.

```powershell
kubectl -n cl2-reporting rollout status deploy/reporting-service
kubectl -n cl2-reporting rollout undo deploy/reporting-service
kubectl -n cl2-reporting rollout undo deploy/cube
kubectl -n cl2-reporting rollout history deploy/reporting-service
```

## Dependency failures

Cube failure: confirm `cube-nginx` still returns `/healthz`, inspect Cube logs,
and restart a single Cube pod; roll back the Cube deployment if both replicas
fail. Trino failure: pause refreshes, verify its platform Service/DNS and query
health, then resume the worker only after a tenant-scoped query succeeds. MinIO
failure: stop refresh/recovery writes, restore S3 connectivity and warehouse
integrity before resuming Trino and Cube. ClickHouse failure: treat HOT results
as unavailable/stale, verify reporting returns its typed storage failure, restore
ClickHouse, and validate tenant-filtered HOT freshness before re-enabling it.

## Recovery SLO and evidence

Measure recovery from the first failed health check to the first successful
tenant-scoped API query. The target is the approved recovery SLO; record the
actual elapsed time, rather than asserting compliance from this template.
Capture the incident time line, `kubectl get pods -o wide`, deployment revisions,
describe/events, Cube/Trino/MinIO/ClickHouse logs, Prometheus target status and
query latency, Tempo trace IDs, refresh-worker output, and the tenant-isolation
query result. Store these with the change/incident identifier and mark any
missing evidence explicitly.
