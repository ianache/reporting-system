# CL2 Reporting Semantic Layer PoC — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construir una PoC reproducible que permita decidir, mediante evidencia funcional, de seguridad, rendimiento y operación, si Cube Core debe adoptarse como Semantic Layer de CL2 Reporting sobre Trino + S3/Iceberg.

**Architecture:** CL2 mantiene un modelo semántico canónico independiente del proveedor. `ReportDefinition → CanonicalSemanticQuery → SemanticProvider → CubeSemanticProvider → Cube Core → Trino → Iceberg/S3`. Keycloak/CL2 mantiene autoridad sobre identidad y autorización; Cube recibe un `SecurityContext` validado. La PoC no implementará una Semantic Layer propia completa.

**Tech Stack:** Java 21+, Spring Boot, Maven, Cube Core OSS self-hosted, Trino, Apache Iceberg, Parquet, S3/MinIO, ClickHouse para experimento HOT, Keycloak 26, Docker Compose, Kubernetes/OKE, OpenTelemetry, Prometheus, Loki, Tempo, Grafana, JUnit 5, Testcontainers, k6.

**Spec:** `docs/prd/PRD-CL2-Reporting-Semantic-Layer-PoC.md`

## Global Constraints

- Cube Core debe utilizarse exclusivamente en modalidad OSS self-hosted durante la PoC.
- `ReportDefinition` no puede almacenar SQL, nombres de tablas físicas ni Cube Query JSON como contrato funcional.
- Todo acceso semántico debe pasar por `SemanticProvider`.
- Trino será el Query Engine central de la PoC.
- Silver/Gold utilizarán S3-compatible storage + Parquet + Apache Iceberg.
- Keycloak/CL2 continúa siendo autoridad de identidad/autorización.
- `tenantId` efectivo nunca será controlado por el payload del Report Designer.
- Una fuga cross-tenant constituye un FAIL arquitectónico.
- No construir una Semantic Layer propia completa durante la PoC.
- No construir Report Designer productivo.
- No construir exportación PDF/XLSX productiva.
- Todo desarrollo funcional se realizará con TDD.
- Ningún benchmark es válido sin registrar infraestructura y volumetría.
- Ningún ADR provisional pasa a `accepted` hasta terminar la PoC.
- YAGNI: implementar únicamente capacidades necesarias para responder ADOPT/REJECT.

---

## Estrategia por vertical slices

1. **Foundation:** S3/Iceberg → Trino → Cube.
2. **Semantic:** Canonical Model → SemanticProvider → Cube Adapter.
3. **Security:** Keycloak → SecurityContext → Cube Policies.
4. **Performance & Operations:** Cache → Pre-aggregations → Load → Observability → Resilience → HOT.
5. **Decision:** Evidence → Scorecard → Findings → Final ADR.

---

### Task 1: Bootstrap reproducible del laboratorio

**Files:**
- Create: `pom.xml`
- Create: `compose.yaml`
- Create: `.env.example`
- Create: `README.md`
- Create: `reporting-service/pom.xml`
- Create: `reporting-service/src/main/java/com/comsatel/cl2/reporting/ReportingApplication.java`
- Test: `reporting-service/src/test/java/com/comsatel/cl2/reporting/ApplicationContextTest.java`

**Interfaces:**
- Produces: Spring Boot application and reproducible local environment.

- [ ] **Step 1: Write failing context test**

```java
@SpringBootTest
class ApplicationContextTest {
    @Test
    void contextLoads() {}
}
```

- [ ] **Step 2: Run and verify failure**

```bash
./mvnw -pl reporting-service test
```

- [ ] **Step 3: Implement minimal application**

```java
@SpringBootApplication
public class ReportingApplication {
    public static void main(String[] args) {
        SpringApplication.run(ReportingApplication.class, args);
    }
}
```

- [ ] **Step 4: Add minimal dependencies:** web, validation, security, OAuth2 resource server, actuator, Prometheus, test, Testcontainers.

- [ ] **Step 5: Verify**

```bash
./mvnw clean verify
```

- [ ] **Step 6: Commit**

```bash
git add .
git commit -m "build: bootstrap CL2 semantic reporting PoC"
```

### Task 2: S3/MinIO + Iceberg + Trino

**Files:**
- Create: `trino/catalog/iceberg.properties`
- Create: `lakehouse/sql/001-create-schema.sql`
- Create: `lakehouse/sql/010-unit-daily-activity.sql`
- Modify: `compose.yaml`
- Test: `tests/foundation/verify-trino.sh`

**Interfaces:**
- Produces: `iceberg.cl2_poc.unit_daily_activity`.

- [ ] Write a failing Trino connectivity/count test.
- [ ] Configure the Iceberg catalog against S3-compatible storage.
- [ ] Create `iceberg.cl2_poc`.
- [ ] Create `unit_daily_activity` with tenant/distributor/customer/unit/date and activity metrics.
- [ ] Seed at least two tenants.
- [ ] Run `bash tests/foundation/verify-trino.sh` and verify PASS.
- [ ] Commit: `feat: add Trino Iceberg lakehouse foundation`.

### Task 3: Cube Core → Trino

**Files:**
- Create: `cube/model/UnitDailyActivity.yml`
- Modify: `compose.yaml`
- Test: `tests/foundation/verify-cube.sh`

**Interfaces:**
- Consumes: Trino Iceberg catalog.
- Produces: semantic metadata and Total Distance by Unit query.

- [ ] Write failing Cube metadata smoke test.
- [ ] Model unit, date, distance and maxSpeed.
- [ ] Start Cube.
- [ ] Verify `/cubejs-api/v1/meta`.
- [ ] Execute Total Distance by Unit.
- [ ] Compare with equivalent Trino SQL result.
- [ ] Commit: `feat: connect Cube Core to Trino`.

## Gate 1 — Foundation

Must demonstrate `S3/Iceberg ← Trino ← Cube Core` with correct persisted results. Stop and record a blocker if the OSS candidate cannot support this architecture viably.

---

### Task 4: Canonical Semantic Model

**Files:**
- Create focused records under `reporting-service/src/main/java/com/comsatel/cl2/reporting/semantic/`
- Test: `SemanticQueryTest.java`

**Interfaces:**
- Produces: `SemanticQuery`, `SemanticDataset`, `SemanticDimension`, `SemanticMetric`, `SemanticFilter`, `SemanticSort`, `SemanticRelationship`, `SemanticResult`.

- [ ] Write failing `SemanticQuery` construction test.
- [ ] Implement immutable records.
- [ ] Verify tests.
- [ ] Commit: `feat: add canonical semantic query model`.

### Task 5: SemanticProvider abstraction

**Files:**
- Create: `SemanticProvider.java`
- Create: `MockSemanticProvider.java`
- Test: `SemanticProviderContractTest.java`

**Interfaces:**
- Produces:
  - `getDatasets()`
  - `getDataset(String id)`
  - `validate(SemanticQuery, ReportingSecurityContext)`
  - `execute(SemanticQuery, ReportingSecurityContext)`
  - `explain(SemanticQuery, ReportingSecurityContext)`

- [ ] Write failing provider contract test.
- [ ] Define interface.
- [ ] Implement deterministic mock provider.
- [ ] Verify.
- [ ] Commit: `feat: introduce semantic provider abstraction`.

### Task 6: CubeSemanticProvider

**Files:**
- Create: `cube/CubeClient.java`
- Create: `cube/CubeQueryMapper.java`
- Create: `cube/CubeSemanticProvider.java`
- Test: `CubeQueryMapperTest.java`
- Test: `CubeSemanticProviderIT.java`

**Interfaces:**
- Consumes: canonical `SemanticQuery` and trusted security context.
- Produces: Cube request internally and canonical `SemanticResult`.

- [x] Write failing canonical-to-Cube mapping test.
- [x] Implement `CubeQueryMapper`.
- [x] Implement HTTP-only `CubeClient`.
- [x] Implement `CubeSemanticProvider`.
- [x] Run integration test against Cube/Trino/Iceberg.
- [ ] Commit: `feat: implement Cube semantic provider`.

### Task 7: Unit / Trip / Alert semantic relationships

**Files:**
- Create: `lakehouse/sql/020-trip-summary.sql`
- Create: `lakehouse/sql/030-alert-summary.sql`
- Create: `cube/model/TripSummary.yml`
- Create: `cube/model/AlertSummary.yml`
- Create: `cube/model/views/VehicleActivity.yml`
- Test: `tests/semantic/semantic-cases.http`

- [x] Create Gold tables.
- [x] Seed 1 vehicle with 3 trips and 5 alerts.
- [x] Model relationships.
- [x] Query Vehicle + Total Distance + Alert Count.
- [x] Compute expected result from source datasets.
- [x] Verify no fan-out duplication.
- [ ] Commit: `feat: model telematics semantic relationships`.

## Gate 2 — Semantic

UC-01 through UC-06 execute through `SemanticQuery → SemanticProvider → CubeSemanticProvider`, including correct Distance + Alerts + Trips aggregation. Gate 2 passed on 2026-08-22 with seven integration scenarios.

---

### Task 8: CL2 ReportingSecurityContext

**Files:**
- Create: `security/ReportingSecurityContext.java`
- Create: `security/SecurityContextResolver.java`
- Test: `SecurityContextResolverTest.java`

**Interfaces:**
- Produces `ReportingSecurityContext(tenantId,userId,roles,distributorIds,customerIds,unitIds)`.

- [x] Write failing JWT tenant resolution test.
- [x] Implement immutable context.
- [x] Implement resolver using validated JWT only.
- [x] Verify request body/query cannot determine effective tenant.
- [ ] Commit: `feat: derive reporting security context from JWT`.

### Task 9: SecurityContext → Cube

**Files:**
- Create: `security/CubeSecurityContextMapper.java`
- Modify: `cube/CubeClient.java`
- Test: `CubeSecurityContextMapperTest.java`

- [x] Write failing tenant/customer scope mapping test.
- [x] Implement mapper.
- [x] Propagate context from backend to Cube.
- [x] Verify user payload cannot overwrite it.
- [ ] Commit: `feat: propagate trusted security context to Cube`.

### Task 10: Negative multitenant tests

**Files:**
- Create: `tests/security/multitenant-security-test.js`
- Create: `docs/findings/security-findings.md`

- [x] Seed TENANT-A/A1/A11,A12; A2/A21; TENANT-B/B1/B11.
- [x] Verify Tenant A → A PASS.
- [x] Verify Tenant A → B DENY.
- [x] Verify A1 → A21 DENY through trusted customer scope.
- [x] Verify A1 → B11 DENY.
- [x] Manipulate tenant in HTTP payload and verify scope unchanged.
- [x] Omit security context and verify DENY.
- [x] Record identity, requested/effective scope, expected/actual and PASS/FAIL.
- [ ] Commit: `test: validate cross-tenant semantic isolation`.

## Gate 3 — Security

`crossTenantLeaks == 0`. Gate 3 passed for the current PoC slice on 2026-08-22.

---

### Task 11: Deterministic telematics data generator

**Files:**
- Create: `lakehouse/generator/generate.py`
- Create: `lakehouse/generator/requirements.txt`
- Create: `lakehouse/generator/README.md`

- [x] Implement `--seed 20260822`.
- [x] Generate unit daily activity.
- [x] Generate trips.
- [x] Generate alerts.
- [x] Generate high-cardinality location events.
- [x] Validate tenant → customer → unit and child relationships.
- [ ] Load Iceberg.
- [x] Support S=10/7d, M=1000/90d, L=10000+/12m.
- [ ] Commit: `test: add deterministic telematics data generator`.

### Task 12: k6 benchmark suite

**Files:**
- Create scripts for simple aggregate, interactive, historical, complex joins and high cardinality under `tests/performance/k6/`.

- [ ] P1: 1 tenant, 1 customer, 30 days, 1 metric.
- [ ] P2: 50 units, 30 days, 5 dimensions, 5 metrics.
- [ ] P3: 500 units, 12 months.
- [ ] P4: Vehicle + Trips + Alerts + Customer.
- [ ] P5: Unit + timestamp.
- [ ] Run concurrency 1,10,25,50,100.
- [ ] Record P50/P95/P99, throughput and error rate.
- [ ] Compare against Interactive P50≤2s, P95≤5s; Standard P95≤10s.
- [ ] Commit: `perf: add semantic reporting benchmark suite`.

### Task 13: Cache and pre-aggregation comparison

**Files:**
- Create: `tests/performance/run-cache-comparison.sh`
- Create: `docs/findings/performance-findings.md`
- Modify Cube models only where experiment requires.

- [x] Capture cold baseline.
- [x] Capture warm results and hit/miss.
- [x] Add pre-aggregation for selected case.
- [x] Repeat benchmark.
- [ ] Compare latency, CPU, RAM, storage, refresh duration and operational complexity.
- [ ] Commit: `perf: evaluate Cube cache and pre-aggregations`.

### Task 14: End-to-end observability

**Files:**
- Create Prometheus, Loki, Tempo and Grafana provisioning under `observability/`.
- Modify Reporting Service and compose configuration.

- [ ] Instrument Reporting Service with OpenTelemetry.
- [ ] Propagate `trace_id`.
- [ ] Capture tenant_id, semantic_dataset, query hash, duration and status.
- [ ] Capture `trino_query_id` where accessible.
- [ ] Provision dashboard for request rate, latency, errors, Cube/Trino latency and resources.
- [ ] Execute a query and verify traceability.
- [ ] Commit: `feat: add end-to-end PoC observability`.

### Task 15: Resilience tests

**Files:**
- Create scripts for Cube down, Trino down, storage down and query timeout.
- Create: `docs/findings/operational-findings.md`.

- [ ] Stop Cube → typed observable error.
- [ ] Stop Trino → `QUERY_ENGINE_UNAVAILABLE`.
- [ ] Make storage unavailable → controlled error.
- [ ] Force timeout → `QUERY_TIMEOUT`.
- [ ] Invalid semantic query → `INVALID_SEMANTIC_QUERY`.
- [ ] Restart Cube under traffic and measure recovery.
- [ ] Document results.
- [ ] Commit: `test: validate semantic platform resilience`.

### Task 16: HOT Layer experiment

**Files:**
- Create: `clickhouse/init.sql`
- Create: `tests/performance/hot-query.js`
- Create: `docs/findings/hot-layer-findings.md`
- Modify: `compose.yaml`

- [ ] Create/load 24–48h `recent_location_events`.
- [ ] Test A: Cube → Trino → Iceberg + ClickHouse.
- [ ] Measure A.
- [ ] Test B: Reporting Service combines Cube/Trino/Iceberg with direct ClickHouse HOT.
- [ ] Measure B.
- [ ] Compare semantic consistency, latency, complexity, failure modes and maintainability.
- [ ] Record recommendation.
- [ ] Commit: `experiment: evaluate semantic HOT layer integration`.

## Gate 4 — Performance & Operations

Record P50/P95/P99, 50/100 concurrency, cache/pre-aggregation improvement, Cube/Trino resources, error rate and restart recovery. Do not change targets after results without explicit documentation.

---

### Task 17: Cube Core OSS capability evidence

**Files:**
- Create: `docs/findings/cube-core-oss-capabilities.md`

- [ ] Record exact Cube version.
- [ ] Verify Dimensions, Measures, Joins, Views, Access Policies, Trino, Cache, Pre-aggregations, Multitenancy pattern, Kubernetes and Observability.
- [ ] Link each result to evidence.
- [ ] Identify accidental commercial dependencies.
- [ ] Commit: `docs: record Cube Core OSS capability evidence`.

### Task 18: Semantic model versioning

**Files:**
- Create: `tests/semantic/versioning/`
- Modify/Create: `docs/findings/semantic-findings.md`

- [ ] V1 create `distance.total` and persist a ReportDefinition fixture.
- [ ] V2 add `distance.averageDaily`; verify V1 still executes.
- [ ] V3 deprecate/rename one metric.
- [ ] Execute old ReportDefinition.
- [ ] Choose evidence-based strategy: backward compatibility, versioned semantic model or explicit migration.
- [ ] Commit: `test: evaluate semantic model evolution`.

### Task 19: Architectural scorecard

**Files:**
- Create: `docs/findings/final-scorecard.md`

Weights:
- Time-to-market 15%
- Semantic capability 15%
- Security/multitenancy 15%
- Performance 10%
- Stack integration 10%
- Maintainability 10%
- Extensibility 10%
- Lock-in 5%
- AI readiness 5%
- Maturity 5%

- [ ] Score only with test/benchmark/experiment/documented evidence.
- [ ] Classify gaps as BLOCKER, MAJOR, MINOR or ACCEPTED TRADE-OFF.
- [ ] Commit: `docs: score Cube Core architecture from PoC evidence`.

### Task 20: Final ADOPT / REJECT ADR

**Files:**
- Create: `docs/adrs/ADR-006-semantic-layer-final-decision.md`
- Modify ADR-001 through ADR-005 only according to evidence.

- [ ] Collect Foundation, Semantic, Security, Performance, Operations, OSS and Versioning gates.
- [ ] ADOPT only when semantic blockers=0, crossTenantLeaks=0, mandatory OSS capabilities pass, performance/operations are acceptable, provider isolation is validated and versioning is viable.
- [ ] Write exactly ADOPT CUBE CORE or REJECT CUBE CORE as the architectural outcome.
- [ ] Update provisional ADR statuses according to evidence.
- [ ] Commit: `docs: record final semantic layer architecture decision`.

---

## Superpowers/Codex Workflow

Before implementation:

```text
/superpowers:using-superpowers
/superpowers:brainstorming
/superpowers:using-git-worktrees
/superpowers:writing-plans
/superpowers:subagent-driven-development
```

Per task: understand → failing test → RED → minimal implementation → GREEN → refactor → relevant tests → commit.

Use `/superpowers:systematic-debugging` for defects, `/superpowers:requesting-code-review` at the end of each slice, `/superpowers:receiving-code-review` for review feedback, and `/superpowers:verification-before-completion` before declaring a gate PASS.

At PoC completion use `/superpowers:finishing-a-development-branch`.

## Git strategy

Create isolated worktree at execution time:

```bash
git worktree add ../cl2-reporting-semantic-poc -b feature/cl2-reporting-semantic-poc
```

Keep commits small, semantic and aligned to task boundaries.

## CI minimum

```text
BUILD → UNIT TEST → INTEGRATION TEST → SEMANTIC TEST → SECURITY TEST → PACKAGE
```

Run performance as a separate `POC BENCHMARK` pipeline using M dataset for routine runs and L dataset for controlled runs.

## Global Definition of Done

Evidence must exist for semantic modeling, relationships/fan-out correctness, canonical model, provider isolation, Cube/Trino/Iceberg integration, multitenant security, negative security tests, OSS capabilities, cache, pre-aggregations, performance, concurrency, resilience, observability, HOT experiment, semantic versioning, operational complexity, final scorecard and final ADR.

## Stop Conditions

Stop early for:
- cross-tenant leak;
- critical CL2 semantic use case not representable;
- unacceptable mandatory commercial dependency;
- unmitigable incorrect aggregation;
- inability to isolate Cube behind `SemanticProvider`.

Do not spend time tuning performance after discovering an unresolved structural blocker.

## Initial Codex instruction

```text
Implement the CL2 Reporting Semantic Layer PoC following:

docs/superpowers/plans/2026-08-22-cl2-reporting-semantic-layer-poc.md

The PRD is:
docs/prd/PRD-CL2-Reporting-Semantic-Layer-PoC.md

The architectural constraints are defined by ADR-001 through ADR-005.

Use subagent-driven development.
Work task-by-task.
Use TDD for implementation.
Do not skip architectural gates.
Do not implement later slices when an earlier gate has failed.
Before declaring each gate complete, use verification-before-completion.
Request code review at the end of every vertical slice.
The objective is evidence for ADOPT/REJECT, not maximizing implemented functionality.
```
