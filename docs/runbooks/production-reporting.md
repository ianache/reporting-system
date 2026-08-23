# Production reporting deployment runbook

> **Deployment-template evidence only.** These manifests and commands have not
> yet been executed against a Kubernetes cluster. Capture the evidence described
> below during the first cluster deployment before treating them as production
> operational evidence.

## Apply and verify

Create a real `reporting-secrets` Secret from the example without committing it,
replace every secret placeholder and the `*.platform.svc.cluster.local` targets,
and promote the explicitly versioned template images to organization-approved
immutable digests before applying in order:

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
`kubectl port-forward svc/prometheus 9090:9090`. Grafana and its CL2 dashboard
are provisioned in the same package and are available through
`kubectl port-forward svc/grafana 3000:3000`. Cube readiness authenticates to
`/cubejs-api/v1/meta` and requires every projected cube/view, so a TCP listener
without the deployed models remains unready. Liveness still detects a stopped
listener.

## Tenant refresh and replica maintenance

Set the single `REPORTING_TENANT_IDS` value to the approved comma-separated
tenant registry in `reporting-config`. Both Cube deployments source
`CUBE_TENANT_IDS` from that same key. Apply it, then restart the Cube API and
refresh worker so both consumers read the new registry:

```powershell
kubectl -n cl2-reporting rollout restart deploy/cube deploy/cube-refresh-worker
kubectl -n cl2-reporting rollout status deploy/cube deploy/cube-refresh-worker
kubectl -n cl2-reporting logs deploy/cube-refresh-worker --since=15m
```

The worker probes only confirm that its Cube/Node process is alive; they do not
claim a pre-aggregation completed. Run the repository refresh script from an
approved operator workstation and confirm its `done` output and the
`reporting_preaggregation_refresh_last_success` Pushgateway/Prometheus metric:

```powershell
$env:REPORTING_TENANT_IDS = 'TENANT-A,TENANT-B'
$env:CUBE_BASE_URL = 'http://localhost:4000'
$env:CUBE_API_SECRET = '<load the deployed Cube secret from the approved secret manager>'
pwsh -File tests/operations/refresh-preaggregations.ps1
```

The refresh script has no signing-secret default. It attempts every configured
tenant, reports each result, and exits nonzero after the loop if any tenant
failed. The `phase0-secret` fallback in `compose.yaml` is local-development-only;
the Kubernetes validator rejects local defaults and mutable image references.

To restart one Cube replica without dropping the proxy endpoint, delete one pod
and wait for its replacement to become ready:

```powershell
kubectl -n cl2-reporting get pods -l app=cube
kubectl -n cl2-reporting delete pod <one-cube-pod>
kubectl -n cl2-reporting wait --for=condition=Ready pod -l app=cube --timeout=180s
```

## Release, configuration, and pause/resume commands

Use immutable image digests (the checked-in explicit tags only make the template
reproducible). Patch an image, wait for its rollout, and preserve
the prior ReplicaSet before moving to the next component. Configuration changes
require applying the ConfigMap and restarting consumers because environment
variables are read at pod start.

```powershell
kubectl -n cl2-reporting set image deployment/reporting-service reporting-service=registry.example.com/cl2/reporting-service@sha256:<digest>
kubectl -n cl2-reporting set image deployment/cube cube=cubejs/cube@sha256:<digest>
kubectl -n cl2-reporting rollout status deployment/reporting-service
kubectl -n cl2-reporting rollout status deployment/cube
kubectl apply -f k8s/configmap.yaml
kubectl -n cl2-reporting rollout restart deployment/reporting-service deployment/cube deployment/cube-refresh-worker
# Pause scheduled refreshes, then resume after dependency recovery.
kubectl -n cl2-reporting scale deployment/cube-refresh-worker --replicas=0
kubectl -n cl2-reporting scale deployment/cube-refresh-worker --replicas=1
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

Use the following executable checks and recovery steps. The dependency Services
are ExternalName placeholders in this template, so run platform restart commands
only for the owning namespace/team after collecting the evidence below.

```powershell
# Reporting service health and its dependency DNS from the same namespace.
kubectl -n cl2-reporting port-forward svc/reporting-service 8080:8080
Invoke-RestMethod http://localhost:8080/actuator/health
kubectl -n cl2-reporting run dns-check --rm -it --restart=Never --image=busybox:1.36 -- nslookup trino
kubectl -n cl2-reporting run trino-query --rm -it --restart=Never --image=trinodb/trino:483 -- trino --server http://trino:8080 --execute 'SELECT 1'

# Cube: inspect and restart one replica; the Nginx health endpoint stays available.
kubectl -n cl2-reporting logs deployment/cube --tail=200
kubectl -n cl2-reporting delete pod (kubectl -n cl2-reporting get pod -l app=cube -o jsonpath='{.items[0].metadata.name}')
kubectl -n cl2-reporting rollout status deployment/cube

# Trino: pause refreshes, validate DNS/query after the platform owner recovers it, then resume.
kubectl -n cl2-reporting scale deployment/cube-refresh-worker --replicas=0
kubectl -n cl2-reporting get svc trino -o yaml
# Owner recovery command: kubectl -n <platform-namespace> rollout restart deployment/trino
kubectl -n cl2-reporting scale deployment/cube-refresh-worker --replicas=1

# MinIO: keep refreshes paused, verify S3/DNS after owner recovery, then verify Trino query.
kubectl -n cl2-reporting run minio-dns --rm -it --restart=Never --image=busybox:1.36 -- nslookup minio
# Owner recovery command: kubectl -n <platform-namespace> rollout restart statefulset/minio

# ClickHouse: check the typed reporting failure, recover platform ClickHouse, then recheck health.
kubectl -n cl2-reporting run clickhouse-dns --rm -it --restart=Never --image=busybox:1.36 -- nslookup clickhouse
# Owner recovery command: kubectl -n <platform-namespace> rollout restart statefulset/clickhouse
Invoke-RestMethod http://localhost:8080/actuator/health
```

## Recovery SLO and evidence

Measure recovery from the first failed health check to the first successful
tenant-scoped API query. The target is the approved recovery SLO; record the
actual elapsed time, rather than asserting compliance from this template.
Capture the incident time line, `kubectl get pods -o wide`, deployment revisions,
describe/events, Cube/Trino/MinIO/ClickHouse logs, Prometheus target status and
query latency, Tempo trace IDs, refresh-worker output, and the tenant-isolation
query result. Store these with the change/incident identifier and mark any
missing evidence explicitly.

```powershell
$incidentStart = Get-Date
kubectl -n cl2-reporting get pods -o wide | Tee-Object evidence-pods.txt
kubectl -n cl2-reporting get events --sort-by=.lastTimestamp | Tee-Object evidence-events.txt
kubectl -n cl2-reporting rollout history deployment/reporting-service | Tee-Object evidence-rollout.txt
kubectl -n cl2-reporting logs deployment/cube-refresh-worker --since=30m | Tee-Object evidence-refresh.txt
# Record the timestamp of the first successful tenant-scoped query as $recoveredAt.
$recoveredAt = Get-Date
"recovery_seconds=$([int]($recoveredAt - $incidentStart).TotalSeconds)" | Tee-Object evidence-slo.txt
```
