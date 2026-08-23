# Architectural scorecard — phase-gate decision

Scale: 1 (weak) to 5 (strong). Scores are limited to observed evidence.

| Criterion | Weight | Score | Weighted | Evidence/gap |
|---|---:|---:|---:|---|
| Time-to-market | 15% | 4 | 0.60 | Working PoC path |
| Semantic capability | 15% | 4 | 0.60 | SemanticProvider and Cube model |
| Security/multitenancy | 15% | 4 | 0.60 | Keycloak, tenant rewrite, negative tests |
| Performance | 10% | 3 | 0.30 | M P1-P5 envelope and HA restart pass; nominal L and production-scale resource delta remain open |
| Stack integration | 10% | 4 | 0.40 | Spring, Cube, Trino, Iceberg |
| Maintainability | 10% | 4 | 0.40 | Provider isolation and version registry |
| Extensibility | 10% | 4 | 0.40 | SemanticProvider and versioning |
| Lock-in | 5% | 3 | 0.15 | Adapter exists; Cube-specific model remains |
| AI readiness | 5% | 3 | 0.15 | Canonical query boundary; no evaluation set yet |
| Maturity | 5% | 3 | 0.15 | Operational gaps remain |

**Updated weighted score: 3.75 / 5.**

Phase-gate outcome: **REJECT CUBE CORE** for production adoption at this
stage, pending the conditions in ADR-006. The score reflects PoC viability,
not production readiness.

Classification:

- BLOCKER: none observed for the PoC gates already passed.
- MAJOR: incomplete end-to-end observability, HOT experiment, and full
  performance envelope prevent a production adoption decision.
- MINOR: native access-policy, Kubernetes, and join/view evidence are absent.
- ACCEPTED TRADE-OFF: static refresh contexts and `latest` image tag for the
  local laboratory.
