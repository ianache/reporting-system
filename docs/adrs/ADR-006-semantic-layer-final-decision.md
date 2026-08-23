# ADR-006: Final semantic-layer architecture decision

**Status:** Rejected for production adoption at this phase gate  
**Date:** 2026-08-22  
**Decision:** **REJECT CUBE CORE**

## Context

The PoC verified the core path `Reporting Service → Cube Core → Trino →
Iceberg/S3`, including Keycloak tenant isolation, Cube cache and
pre-aggregations, typed engine/storage/timeout errors, semantic versioning and
an isolated ClickHouse HOT experiment.

## Decision

**REJECT CUBE CORE** as the production semantic-layer decision for the current
phase. This is a gate decision, not a claim that Cube Core is technically
invalid. The observed PoC path is viable, but the mandatory evidence package
is incomplete for production adoption.

## Reasons

- The nominal L performance point and raw-vs-pre-aggregation resource delta
  are incomplete; the M P1-P5 envelope is now measured.
- The original single-Cube restart test observed 89.91% transient errors, but
  the approved HA topology now uses two Cube replicas behind Nginx. The repeat
  10-VU restart test reached 0% errors while restarting one replica.
- OpenTelemetry/Tempo/Grafana traceability and `trino_query_id` propagation
  are incomplete; the current implementation is a Micrometer/Prometheus
  baseline.
- HOT integration is isolated and has not yet demonstrated combined semantic
  consistency or failure behavior.
- Native access-policy, joins/views, Kubernetes and some OSS capability
  evidence remain partial or untested.

## Conditions to revisit

Reopen the decision only after the scorecard has evidence for the missing
performance, observability, HOT integration and deployment capabilities, with
no cross-tenant leaks and a completed production runbook. The current
`SemanticProvider` boundary and versioned report definitions should be kept so
Cube Core can be re-evaluated without coupling the reporting domain to it.
