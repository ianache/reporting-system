# Pending Requirements Closure Design

**Date:** 2026-08-23  
**Status:** Approved for detailed planning  
**Scope:** Close the implementation and evidence gaps identified by ADR-006 and the final scorecard.

## Goal

Move the CL2 Reporting Semantic Layer PoC toward production-readiness by closing the actionable gaps in operations, observability, HOT integration, Cube capability evidence, authorization, and performance evidence, while preserving the `SemanticProvider` boundary and versioned report definitions.

## Non-goals

- Do not build a native semantic engine in parallel with Cube.
- Do not redesign the canonical semantic model or public query contract unless a failing acceptance test proves it is required.
- Do not claim production readiness from local Docker-only evidence.
- Do not fabricate the nominal L benchmark where the current host lacks disk capacity; provide a reproducible external-run procedure and record the result.

## Architecture

The existing flow remains:

`Keycloak JWT → Reporting Service → SemanticProvider → Cube → Trino → Iceberg/S3`

The HOT path remains an explicit second branch:

`Reporting Service → HotQueryClient → ClickHouse`

Operational capabilities are added around these flows rather than inside the canonical query model. A tenant registry supplies tenant-scoped refresh contexts. The reporting service owns correlation metadata and typed failures; Cube and Trino remain replaceable infrastructure behind existing clients.

## Workstreams

### 1. Production operations

- Introduce a tenant registry abstraction with a deterministic configuration-backed implementation for the PoC.
- Make refresh automation enumerate authorized tenants instead of relying on one static tenant context.
- Add Kubernetes manifests or deployment templates for the reporting service, Cube replicas, refresh worker, Nginx, Trino, Iceberg REST, MinIO, ClickHouse and observability dependencies.
- Document readiness, liveness, secrets, scaling assumptions, rollback and recovery SLOs in a production runbook.
- Extend restart-under-load verification beyond the short local test and clearly label local versus multinode evidence.

Acceptance: refreshes are tenant-scoped without hard-coded single-tenant assumptions; manifests pass schema validation; runbook contains executable commands and recovery targets; failure tests return typed errors.

### 2. End-to-end observability

- Preserve existing trace attributes (`semantic.dataset`, `tenant_id`, `query_hash`, `cube.provider`).
- Capture and propagate `trino_query_id` whenever Cube/provider responses expose it; otherwise record availability as false without inventing an ID.
- Add dashboards for request rate, latency, errors, Cube/Trino correlation, refresh status and resource usage.
- Add an authenticated verification that proves one request can be traced across the reporting service and available downstream spans.

Acceptance: trace correlation is proven when an ID exists, absence is explicit when it does not, and dashboards render the required metrics.

### 3. HOT integration

- Keep historical and HOT results at their declared grains; do not silently merge incompatible rows.
- Add freshness metadata and explicit consistency status to the combined response where needed.
- Define and test replay/dual-write behavior, retention and reconciliation rules.
- Re-run the combined live test after CubeStore/Docker recovery, including tenant isolation and HOT failure behavior.

Acceptance: the combined endpoint has tests for success, stale/missing HOT data, tenant conflict, ClickHouse failure and historical provider failure; the findings document records latency, consistency and failure-mode comparison.

### 4. Cube capability and authorization evidence

- Add representative joined cubes/views and validate aggregate correctness against Trino SQL.
- Add a capability test for native access policies while retaining application-enforced tenant isolation.
- Map production authorization claims for distributor, customer and unit profiles into the trusted security context.
- Preserve negative tests proving payload filters cannot override trusted claims.

Acceptance: joins/views and access-policy results are recorded in the capability matrix; every supported profile has positive and negative authorization tests; no cross-tenant rows are observed.

### 5. Performance evidence

- Complete the P5 model with millisecond-level event timestamps or explicitly document the supported proxy metric.
- Automate raw versus pre-aggregation serving measurements for latency, CPU, memory, network and refresh duration; defer storage growth until refresh-phase instrumentation exists.
- Provide a reproducible nominal-L dataset/load/benchmark command for a host with sufficient capacity.
- Keep post-refresh serving and warm-serving results separate; capture refresh duration independently and defer cold-build resource/storage claims until that phase is instrumented.

Acceptance: M evidence remains reproducible; P5 shape is explicit; raw/pre-aggregation resource delta is measured; the L run is either completed on a suitable host or reported as externally blocked with exact requirements.

### 6. Decision and AI-readiness evidence

- Add a small, versioned semantic evaluation set covering dataset discovery, metric definition, dimensions, filters, tenant scope and invalid requests.
- Recalculate the scorecard only from observed evidence.
- Update ADR-006 only after the required evidence is complete; otherwise retain `REJECT CUBE CORE` for production adoption.

Acceptance: the evaluation set is executable and versioned; scorecard entries link to evidence; the decision status matches the evidence.

## Cross-cutting constraints

- Use TDD for behavior changes: failing test first, then minimal implementation.
- Keep secrets external and preserve current environment-variable configuration.
- Prefer additive, backward-compatible interfaces.
- Every operational claim must distinguish PoC-local, single-node, HA-local and production/multinode evidence.
- Infrastructure-dependent requirements must include a deterministic verification script even when execution is unavailable locally.

## Verification strategy

1. Unit and contract tests for registry, security mapping, observability metadata and HOT response semantics.
2. Integration tests for Cube/Trino, ClickHouse and authenticated reporting requests.
3. PowerShell operational checks for resilience, refresh, dashboards and deployment prerequisites.
4. k6 performance runs with cold/warm labels and captured Docker/resource samples.
5. Documentation audit linking each scorecard row to a test, benchmark or finding.

## Delivery order

1. Tenant registry and operational runbook foundations.
2. Observability correlation and dashboards.
3. HOT consistency contract and live verification.
4. Cube joins/views, access-policy evidence and production claim mapping.
5. Performance automation and external L-run procedure.
6. AI evaluation set, scorecard and final decision update.
