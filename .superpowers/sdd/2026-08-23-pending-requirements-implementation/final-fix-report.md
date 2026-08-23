# Final whole-branch fix report

Date: 2026-08-23

Branch: `feature/pending-requirements`

Fix base: `ae9dc0d`

Implementation mode: one global wave; no subagents or reviewers dispatched.

## Findings closed

1. **Kubernetes Cube and observability**
   - The Cube API and refresh worker now mount `cube.js` and every file currently under `cube/model/cubes/*.yml` at the paths Cube expects.
   - Cube API readiness now checks `/readyz`, authenticates to `/cubejs-api/v1/meta`, and requires `unit_daily_activity`, `trip_summary`, `alert_summary`, `alert_daily_summary`, and `vehicle_activity_view` before the pod becomes ready.
   - The Kubernetes observability package now includes Grafana, its Prometheus datasource, dashboard provider, CL2 dashboard, Service, probes, and externally supplied admin password.
   - Cube uses the verified 1.7.25 repository digest. Prometheus, Tempo, Grafana, Nginx, and reporting-service templates use explicit versions. Static validation rejects `latest` and unresolved version placeholders in Kubernetes manifests.

2. **Refresh signing secret**
   - `refresh-preaggregations.ps1` now requires `CUBE_API_SECRET` (or explicit `-ApiSecret`) and has no forgeable signing default.
   - The production runbook explicitly loads the deployed secret from an approved external source and labels the Compose `phase0-secret` fallback local-only.
   - Kubernetes still sources Cube/reporting credentials exclusively from `reporting-secrets`; local plaintext defaults are rejected by the manifest validator.

3. **Tenant registry and refresh result aggregation**
   - Compose maps `REPORTING_TENANT_IDS` to `CUBE_TENANT_IDS` for both Cube API replicas and the refresh worker.
   - Kubernetes has one tenant source, `REPORTING_TENANT_IDS`; both Cube deployments wire `CUBE_TENANT_IDS` from that ConfigMap key.
   - The refresh script deduplicates the configured registry, attempts every tenant after individual failures, emits per-tenant results/metrics, summarizes all failures, and exits `1` if any tenant failed.

4. **Prometheus target**
   - The unsupported shell expression in `observability/prometheus.yml` was replaced by the concrete Compose target `host.docker.internal:8090`.
   - Compose maps `host.docker.internal` through `host-gateway`, including Linux Docker engines that support the mapping.

5. **HOT empty-data semantics**
   - The latest-event query uses ClickHouse `maxOrNull(event_time)`.
   - A null/empty latest event maps to `HotQueryResult.Consistency.UNAVAILABLE`; malformed or failed storage responses remain typed storage failures.

6. **Performance evidence honesty and functional gating**
   - k6 now applies a `checks: rate==1` threshold, requires non-empty semantic rows, and verifies every requested measure/dimension exists in every returned row.
   - The harness no longer labels serving traffic as `cold-build`; the first run is `post-refresh-serving`, followed by `warm-serving`.
   - Refresh duration remains separately captured. Documentation explicitly defers refresh-phase CPU/memory/network and pre-aggregation storage-growth claims instead of presenting serving samples as cold-build/storage evidence.
   - Existing per-run comparison identity, network-delta, external-mode, and observed-rollup evidence remain intact.

7. **Evaluation and joined-view status contracts**
   - Live semantic evaluation now isolates transport/API execution from local semantic assertions: connection failures exit `2`/`UNAVAILABLE`, assertion mismatches exit `1`/`FAIL`, and expected API errors remain PASS cases.
   - `verify-vehicle-activity-view.ps1` now exits `2` for unreachable readiness, metadata failure, or missing deployed view; it cannot return success with an `UNAVAILABLE` status.

8. **Documentation and validation**
   - Runbook and findings now match tenant wiring, metadata readiness, Grafana provisioning, secret requirements, HOT no-row semantics, evaluation exit codes, and performance evidence limits.
   - Static validators cover manifest image policy/model projection/readiness/Grafana/tenant wiring, Compose tenant propagation, Prometheus target syntax, k6 functional thresholds, and honest run labels.

## Focused regression evidence

- `HotQueryClientTest.marksMissingTenantDataUnavailableAndUsesNullableLatestEventAggregate` failed against `max(event_time)` with HTTP 500, then passed after `maxOrNull`.
- `test_refresh_uses_external_secret_and_reports_every_tenant_before_failure` validates the JWT signature using an operator-owned test secret and confirms both failing tenants are attempted before exit `1`.
- `test_refresh_refuses_to_forge_tokens_without_external_secret` proves the script fails before issuing a refresh without `CUBE_API_SECRET`.
- `test_vehicle_activity_unavailable_is_not_a_successful_verification` proves unreachable Cube exits `2`.
- Semantic evaluation tests prove reachable assertion mismatch is `FAIL`/`1` while transport failure is `UNAVAILABLE`/`2`.
- Performance and Kubernetes static validators fail on the pre-fix tenant, Prometheus, k6, cold-label, mutable-image, missing-model, TCP-only-readiness, and missing-Grafana contracts.

## Verification results

- `mvn test`: **34 passed**, reactor **BUILD SUCCESS**.
- `mvn verify`: attempted in full. All 34 unit tests passed; all 7 live `CubeSemanticProviderIT` cases failed against the already-running Compose project owned by the main checkout (`09-sistema-reportes`, not this worktree). That runtime lacked `alert_daily_summary`; its Trino/Cube dependencies were also not running, causing timeouts. The externally owned stack was not stopped or replaced.
- `python -m pytest -q`: **19 passed**.
- PowerShell AST parse of every `tests/**/*.ps1`: **PASS**.
- Offline PowerShell contracts: Kubernetes static validator, performance contract, semantic error contract, and evaluation fixture validator: **PASS**.
- `node --check` for every repository JavaScript file: **PASS**.
- `docker compose config --quiet` and `docker compose -f phase0/compose.yaml config --quiet`: **PASS**.
- PyYAML parse: **8 Kubernetes files / 23 resources**, all with `apiVersion` and `kind`: **PASS**.
- Registry manifest checks: Cube digest, Prometheus `v3.5.0`, Tempo `2.8.2`, and Grafana `12.1.0`: **PASS**. The initially considered nonexistent Cube `1.7.25` tag was not retained.
- `git diff --check`: **PASS** (Git emitted only the repository's Windows line-ending conversion warnings).

## Checks unavailable or intentionally not mutated

- Kubernetes server-side validation/deployment: `kubectl` is installed, but its cluster context resolves to unreachable `localhost:8080`; `kubeconform` is not installed. Static validation and independent YAML parsing passed.
- Worktree-owned live Compose/k6/Cube/Trino/ClickHouse checks: port `4000` is occupied by the main checkout's Compose project. Replacing that external stack would disrupt user-owned state, so only non-mutating Compose rendering and registry checks were run.
- Credentialed Keycloak/reporting-service and live semantic evaluation: no approved runtime credentials were supplied.
- Nominal-L benchmark and cold-build resource/storage evidence remain deferred exactly as documented; no unsupported evidence claim was added.
- No `package.json`/npm test project exists; Node syntax checks are the available JavaScript gate. PowerShell 7 (`pwsh`) is not installed, so scripts were parsed/executed with Windows PowerShell while the existing dual-response API contract remained statically verified.
