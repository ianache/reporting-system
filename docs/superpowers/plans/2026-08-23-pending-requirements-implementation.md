# Pending Requirements Closure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the actionable production-readiness gaps identified by ADR-006 while preserving the existing `SemanticProvider` boundary and versioned report definitions.

**Architecture:** Additive changes will surround the existing `Reporting Service → SemanticProvider → Cube → Trino` flow. Tenant refresh configuration, downstream correlation, HOT freshness/consistency, deployment evidence and benchmark tooling will be introduced behind focused interfaces and scripts; no native semantic engine will be built.

**Tech Stack:** Java 21, Spring Boot, JUnit 5, Mockito only where external collaborators are unavoidable, PowerShell, Node/Cube Core, Docker Compose, Kubernetes YAML, k6, Prometheus, Grafana and Tempo.

**Spec:** `docs/superpowers/specs/2026-08-23-pending-requirements-design.md`

## Global Constraints

- Use TDD for every Java behavior change: write one failing test, run it, implement the minimum, run the focused test, then run the relevant suite.
- Preserve existing constructors and JSON fields when possible; add overloads or additive fields for compatibility.
- Keep secrets in environment variables; do not add credentials to manifests, scripts or fixtures.
- Do not claim nominal-L completion unless the benchmark actually runs; provide an external-run procedure when local disk is insufficient.
- Every finding must label evidence as PoC-local, HA-local, single-node production-like or multinode.
- Keep `SemanticProvider` as the only semantic execution boundary used by the reporting domain.

---

### Task 1: Tenant registry and tenant-scoped refresh configuration

**Files:**
- Create: `reporting-service/src/main/java/com/comsatel/cl2/reporting/operations/TenantRegistry.java`
- Create: `reporting-service/src/main/java/com/comsatel/cl2/reporting/operations/ConfiguredTenantRegistry.java`
- Create: `reporting-service/src/test/java/com/comsatel/cl2/reporting/operations/ConfiguredTenantRegistryTest.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/ReportingConfiguration.java`
- Modify: `reporting-service/src/main/resources/application.yml`
- Modify: `cube/cube.js`
- Modify: `tests/operations/refresh-preaggregations.ps1`

**Interfaces:**
- `TenantRegistry.tenantIds()` returns an immutable `Set<String>`.
- `ConfiguredTenantRegistry(String csv)` trims values, rejects an empty configuration and rejects duplicate/blank IDs.
- Spring exposes `TenantRegistry` from `app.reporting.tenant-ids`.

- [x] **Step 1: Write the failing registry tests**

```java
@Test
void parsesConfiguredTenantIdsAsAnImmutableSet() {
    var registry = new ConfiguredTenantRegistry(" TENANT-A, TENANT-B,TENANT-A ");
    assertThat(registry.tenantIds()).containsExactlyInAnyOrder("TENANT-A", "TENANT-B");
    assertThatThrownBy(() -> registry.tenantIds().add("TENANT-C"))
            .isInstanceOf(UnsupportedOperationException.class);
}

@Test
void rejectsBlankTenantConfiguration() {
    assertThatThrownBy(() -> new ConfiguredTenantRegistry(" , "))
            .isInstanceOf(IllegalArgumentException.class)
            .hasMessageContaining("tenant");
}
```

- [x] **Step 2: Run the focused test and verify RED**

Run: `mvn -pl reporting-service -Dtest=ConfiguredTenantRegistryTest test`

Expected: FAIL because `TenantRegistry` and `ConfiguredTenantRegistry` do not exist.

- [x] **Step 3: Implement the minimal registry and Spring bean**

Implement the interface, constructor validation and immutable set. Add:

```yaml
app:
  reporting:
    tenant-ids: ${REPORTING_TENANT_IDS:TENANT-A}
```

Register the bean in `ReportingConfiguration` with `@Value("${app.reporting.tenant-ids}")`.

- [x] **Step 4: Make Cube and refresh automation consume the same configuration**

In `cube/cube.js`, parse `CUBE_TENANT_IDS` as a comma-separated list and return one `securityContext.tenant_id` per value. Preserve `TENANT-A` as the default for local Compose. In `refresh-preaggregations.ps1`, replace the single required tenant with `-TenantIds`, defaulting to `$env:REPORTING_TENANT_IDS`, invoke the existing refresh logic once per tenant, and print one status line per tenant.

- [x] **Step 5: Run focused tests and configuration checks**

Run: `mvn -pl reporting-service -Dtest=ConfiguredTenantRegistryTest,ApplicationContextTest test`

Run: `node -e "const c=require('./cube/cube.js'); if(c.scheduledRefreshContexts().length!==1) process.exit(1)"` with no `CUBE_TENANT_IDS`.

Expected: PASS; no credentials are introduced.

- [x] **Step 6: Commit**

```text
feat: add tenant registry for scoped refreshes
```

### Task 2: Downstream query correlation and observability evidence

**Files:**
- Create: `reporting-service/src/test/java/com/comsatel/cl2/reporting/cube/HttpCubeClientObservabilityTest.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/cube/HttpCubeClient.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/ReportingConfiguration.java`
- Modify: `observability/prometheus.yml`
- Modify: `observability/grafana/provisioning/dashboards/cl2-reporting.json`
- Modify: `docs/findings/observability-findings.md`

**Interfaces:**
- Preserve `HttpCubeClient(String, String)` and `HttpCubeClient(String, String, Tracer)`.
- Add an overload accepting `MeterRegistry` without changing `CubeClient.execute`.
- Record `trino_query_id.available` as `true`/`false`; record the ID only when supplied by a header or response body.

- [x] **Step 1: Write failing tests for header, body and absent correlation**

Use an in-process `HttpServer` returning each response shape and a test tracer/span. Assert that a header `X-Trino-Query-Id` creates `trino_query_id` and availability `true`, a JSON `queryId` creates the same tag, and a response without an ID creates only availability `false`.

- [x] **Step 2: Run the focused test and verify RED**

Run: `mvn -pl reporting-service -Dtest=HttpCubeClientObservabilityTest test`

Expected: FAIL on the new meter/correlation assertions.

- [x] **Step 3: Implement minimal meter wiring**

Inject an optional `MeterRegistry` into `HttpCubeClient`, preserve the existing constructors by delegating to a new constructor, and increment `reporting_cube_query_correlation_total{available="true|false"}` in `tagQueryCorrelation`.

- [x] **Step 4: Add dashboard panels and scrape configuration**

Add panels for request rate, semantic latency, error rate, correlation availability and pre-aggregation refresh status. Keep the existing service target on port 8090 and make the target configurable through `REPORTING_SERVICE_HOST`/`REPORTING_SERVICE_PORT`.

- [x] **Step 5: Run tests and static configuration validation**

Run: `mvn -pl reporting-service test` and `docker compose config`.

Expected: PASS; dashboard JSON remains valid and no fake query ID is emitted.

- [x] **Step 6: Update findings and commit**

Record the tested response shapes and whether the current Cube image exposes a real ID. Commit as:

```text
feat: complete downstream query observability
```

### Task 3: HOT freshness, consistency and failure contract

**Files:**
- Create: `reporting-service/src/main/java/com/comsatel/cl2/reporting/hot/HotQueryResult.java`
- Create: `reporting-service/src/test/java/com/comsatel/cl2/reporting/hot/HotQueryClientTest.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/hot/HotQueryClient.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/hot/CombinedSemanticResult.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/hot/HotSemanticController.java`
- Modify: `clickhouse/init.sql`
- Modify: `tests/operations/verify-hot-integration.ps1`
- Modify: `docs/findings/hot-layer-findings.md`

**Interfaces:**
- `HotQueryResult` contains immutable `rows`, `observedAt`, `latestEventAt` and `consistency` values.
- `CombinedSemanticResult` retains `historical` and the existing `hot` JSON array, and adds `hotObservedAt`, `hotLatestEventAt` and `consistency` additively.
- Consistency values are `CURRENT`, `STALE` or `UNAVAILABLE`.

- [x] **Step 1: Write failing HOT contract tests**

Add tests for a successful JSON response with nullable latest-event aggregation, an empty tenant partition producing `UNAVAILABLE`, a response older than the configured freshness window producing `STALE`, malformed/HTTP error responses mapping to `StorageUnavailableException`, and a tenant-filtered query containing the trusted tenant only.

- [x] **Step 2: Run the focused tests and verify RED**

Run: `mvn -pl reporting-service -Dtest=HotQueryClientTest test`

Expected: FAIL because the result type and freshness fields are absent.

- [x] **Step 3: Implement the minimal HOT result contract**

Extend the ClickHouse query with `maxOrNull(event_time)` as the latest-event source, parse null as no data, calculate freshness using `app.hot.max-age-seconds` (default 300), and preserve the existing row mapping. Keep `HotQueryClient.averageSpeedByUnit` as a compatibility method delegating to the richer result method.

- [x] **Step 4: Add endpoint response metadata without changing historical semantics**

Have `HotSemanticController` call the richer method and return both row sets plus metadata. Historical provider failures remain typed by the existing Cube path; HOT failures return HTTP 503 through the existing error handler and report `UNAVAILABLE` only when a partial-response policy is explicitly enabled.

- [x] **Step 5: Run service tests and Compose verification**

Run: `mvn -pl reporting-service test`; then `docker compose up -d` and `pwsh -File tests/operations/verify-hot-integration.ps1` when Keycloak credentials are available.

Expected: unit tests pass; live verification either passes or records the exact infrastructure blocker without weakening assertions.

- [x] **Step 6: Document replay, retention and reconciliation rules and commit**

Add the chosen freshness window, event-time source, replay expectation, retention period and reconciliation procedure to the HOT findings. Commit as:

```text
feat: add HOT freshness and consistency contract
```

### Task 4: Cube joins/views and production authorization claims

**Files:**
- Create: `cube/model/cubes/vehicle_activity_view.yml`
- Create: `reporting-service/src/test/java/com/comsatel/cl2/reporting/security/ProductionClaimsMappingTest.java`
- Modify: `cube/model/cubes/unit_daily_activity.yml`
- Modify: `cube/model/cubes/trip_summary.yml`
- Modify: `cube/model/cubes/alert_summary.yml`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/security/SecurityContextResolver.java`
- Modify: `reporting-service/src/main/java/com/comsatel/cl2/reporting/security/ReportingSecurityContext.java`
- Modify: `tests/security/verify-keycloak.ps1`
- Modify: `docs/findings/cube-core-oss-capabilities.md`
- Modify: `docs/findings/security-findings.md`

**Interfaces:**
- Keep `ReportingSecurityContext` immutable and backward-compatible.
- Map configured claim names for `tenant_id`, distributor IDs, customer IDs and unit IDs; missing tenant remains denied.
- Keep application-side trusted filters and add only evidence for native Cube policies.

- [x] **Step 1: Write failing authorization tests**

Cover a JWT with distributor/customer/unit claims, a JWT with no tenant, and a request payload containing conflicting IDs. Assert the resolved context contains only trusted claim values and the conflicting payload cannot widen scope.

- [x] **Step 2: Run the focused tests and verify RED**

Run: `mvn -pl reporting-service -Dtest=ProductionClaimsMappingTest,SecurityContextResolverTest,CubeSecurityContextMapperTest test`

Expected: FAIL for the production claim names and mappings not yet configured.

- [x] **Step 3: Implement configurable claim extraction**

Add claim-name properties under `app.security.claims`, normalize scalar and array claims into immutable sets, and preserve the existing `tenant_id` behavior. Do not accept claim values from the request body.

- [x] **Step 4: Add a joined Cube view and correctness fixture**

Define one representative view joining daily activity, trips and alerts at unit/day grain. Add a fixture query and compare its expected aggregates with the equivalent Trino SQL in the existing integration-test style.

- [x] **Step 5: Add native access-policy evidence**

Configure one policy on the representative model, then extend the capability matrix with PASS/PARTIAL/GAP and the exact test command. Keep the application query-rewrite negative test unchanged and passing.

- [x] **Step 6: Run tests and commit**

Run: `mvn -pl reporting-service test`; run the Cube metadata/query verification when Compose is healthy. Commit as:

```text
feat: validate joined semantic models and production claims
```

### Task 5: Kubernetes deployment and production runbook

**Files:**
- Create: `k8s/namespace.yaml`
- Create: `k8s/configmap.yaml`
- Create: `k8s/secret.example.yaml`
- Create: `k8s/reporting-service.yaml`
- Create: `k8s/cube.yaml`
- Create: `k8s/cube-refresh-worker.yaml`
- Create: `k8s/nginx.yaml`
- Create: `k8s/observability.yaml`
- Create: `tests/operations/verify-kubernetes-manifests.ps1`
- Create: `docs/runbooks/production-reporting.md`
- Modify: `README.md`

**Interfaces:**
- All manifests consume secret values through Kubernetes Secret references; `secret.example.yaml` contains names only and no real values.
- Reporting service receives the same environment variables as Compose.
- The runbook defines readiness/liveness, rollout, rollback, refresh, outage handling and SLO measurement.

- [x] **Step 1: Write the manifest verification test**

Create a PowerShell check that requires `kubectl` or `kubeconform`, validates every `k8s/*.yaml`, rejects plaintext secret values matching the Compose defaults, and verifies Deployments have probes.

- [x] **Step 2: Run it and verify RED**

Run: `pwsh -File tests/operations/verify-kubernetes-manifests.ps1`

Expected: FAIL because the `k8s` directory does not exist.

- [x] **Step 3: Add the minimal manifests**

Use Deployments for reporting service, two Cube replicas, refresh worker and observability; a Service for each internal dependency; and an Nginx configuration equivalent to `observability/cube-nginx.conf`. Reference images through variables or documented overlays.

- [x] **Step 4: Add the runbook**

Document commands for `kubectl apply`, health checks, tenant refresh, single-replica restart, Cube/Trino/MinIO/ClickHouse failure, rollback and evidence capture. Explicitly label this as deployment-template evidence until executed on a cluster.

- [x] **Step 5: Validate and commit**

Run: `pwsh -File tests/operations/verify-kubernetes-manifests.ps1`; run `docker compose config` to ensure shared environment names remain valid. Commit as:

```text
docs: add Kubernetes deployment and production runbook
```

### Task 6: P5, raw/pre-aggregation comparison and nominal-L procedure

**Files:**
- Create: `tests/performance/compare-raw-preaggregation.ps1`
- Create: `tests/performance/run-nominal-l.ps1`
- Modify: `lakehouse/generator/generate.py`
- Modify: `lakehouse/generator/tests/test_generate.py`
- Modify: `tests/performance/k6/semantic-load.js`
- Modify: `tests/performance/measure-docker.ps1`
- Modify: `docs/findings/performance-findings.md`
- Modify: `lakehouse/generator/README.md`

**Interfaces:**
- Generated location events include deterministic `event_time` with millisecond precision.
- `compare-raw-preaggregation.ps1` writes one result directory containing k6 output, Docker samples, refresh duration and a raw/pre-aggregation label.
- `run-nominal-l.ps1` validates free disk before loading and exits with the exact required capacity when insufficient.

- [x] **Step 1: Write failing generator and script contract tests**

Add a generator test asserting event timestamps are deterministic and millisecond-precise. Add PowerShell checks for missing `CUBE_TOKEN`, insufficient disk and output files named with the dataset/query mode.

- [x] **Step 2: Run focused tests and verify RED**

Run: `python -m pytest lakehouse/generator/tests/test_generate.py -q` and `pwsh -File tests/performance/run-nominal-l.ps1 -WhatIf`.

Expected: the new timestamp assertion and script parameter behavior fail before implementation.

- [x] **Step 3: Implement deterministic timestamps and explicit benchmark modes**

Generate timestamps from the existing seed and row index; do not use wall-clock time. Add `-QueryMode raw|preaggregation`, `-Dataset M|L`, and `-OutputDirectory` to the scripts. Capture post-refresh serving and warm-serving runs separately, record refresh duration, and defer cold-build resource/storage claims until that phase is instrumented.

- [x] **Step 4: Implement resource-delta reporting**

Aggregate the existing `measure-docker.ps1` samples by container and mode, calculate CPU, memory, network and elapsed refresh deltas, and write a Markdown summary with the exact k6 command and dataset metadata.

- [x] **Step 5: Execute available M/P5 verification**

Run the generator tests, an M-scale raw/pre-aggregation comparison and the P5 load shape. If the local environment cannot run L, verify the preflight failure and document the required free disk/host profile instead of fabricating results.

- [x] **Step 6: Commit**

```text
perf: automate raw preaggregation and nominal-L evidence
```

### Task 7: AI evaluation set, scorecard and final evidence audit

**Files:**
- Create: `tests/evaluation/semantic-evaluation.json`
- Create: `tests/evaluation/run-semantic-evaluation.ps1`
- Create: `docs/findings/ai-readiness-findings.md`
- Modify: `docs/findings/final-scorecard.md`
- Modify: `docs/adrs/ADR-006-semantic-layer-final-decision.md`
- Modify: `README.md`

**Interfaces:**
- Evaluation cases contain `name`, `query`, `expectedDataset`, `expectedMembers`, `expectedTenant` and `expectedError`.
- The runner calls the existing semantic endpoint using a supplied `REPORTING_TOKEN`, exits non-zero on mismatch and never embeds a token in output.

- [x] **Step 1: Write the evaluation runner test fixture**

Add cases for dataset discovery, metric plus dimension selection, date filter, tenant scope and invalid member. Define the expected JSON shape in the fixture before writing the runner.

- [x] **Step 2: Run the runner in validation mode and verify RED**

Run: `pwsh -File tests/evaluation/run-semantic-evaluation.ps1 -ValidateFixture`

Expected: FAIL because the fixture schema and runner do not exist.

- [x] **Step 3: Implement the deterministic runner**

Validate required fields, send requests to `REPORTING_BASE_URL` (default `http://localhost:8090`), compare only the declared expectations, redact authorization headers and print one PASS/FAIL line per case.

- [x] **Step 4: Recalculate evidence classifications**

Update the scorecard only with linked evidence from tests, benchmark outputs or findings. Keep `REJECT CUBE CORE` unless every ADR-006 revisit condition is satisfied.

- [x] **Step 5: Run the complete available verification and commit**

Run: `mvn -pl reporting-service test`; generator tests; manifest validation; evaluation fixture validation; `docker compose config`; and any available live checks. Commit as:

```text
docs: complete pending requirements evidence audit
```

## Final verification checklist

- [x] `mvn -pl reporting-service test` passes.
- [x] Generator tests pass.
- [x] `docker compose config` passes.
- [x] Kubernetes manifest validation passes or records the missing cluster/tool explicitly.
- [x] HOT live verification passes or records the Docker/CubeStore blocker.
- [x] M raw/pre-aggregation evidence is stored with cold/warm labels.
- [x] Nominal L is completed on a suitable host or documented as externally blocked.
- [x] Scorecard links every major/minor gap to evidence.
- [x] ADR-006 status matches the evidence and does not claim production readiness prematurely.
