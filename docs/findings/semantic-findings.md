---
title: "Semantic slice findings"
date: 2026-08-22
status: pass
---

# Semantic slice findings

## Implemented

- Immutable canonical records: `SemanticQuery`, dimensions, metrics, filters and sorts.
- `SemanticProvider` contract.
- Deterministic `MockSemanticProvider`.
- `CubeQueryMapper` and `HttpCubeClient`.
- `CubeSemanticProvider` with trusted tenant filter injection.
- Unit daily activity, trip summary and alert summary cubes.

## Evidence

- Unit tests: 6 passing.
- Integration tests: 7 passing through the running Cube/Trino stack.
- Canonical query `distance.total + trip.count + alert.count` returned for A11:
  - 10 km;
  - 3 trips;
  - 5 alerts.
- The result passed without fan-out duplication.
- UC-02 customer report: customer grouping with distance, trips and alerts.
- UC-03 alert-type breakdown: alert type dimension with alert count.
- UC-04 driving indicators: maximum/average speed, idle time and alerts.
- UC-05 time series: unit plus calendar day.
- UC-06 combined filters: customer equality, date range and maximum speed threshold.

## Cube-specific findings

- Cubes participating in joins require an explicit primary key for aggregate correctness.
- Composite daily keys must qualify columns with `{CUBE}` when multiple joined cubes expose the same column names.
- Cube REST returns numeric aggregate values as strings; the HTTP adapter normalizes them into canonical numeric values.

## Gate 2 status

**PASS for Gate 2.** UC-01 through UC-06 are covered by executable integration scenarios against the running Cube/Trino stack. The adapter keeps the canonical contract independent of Cube member names and injects the trusted tenant filter from `ReportingSecurityContext`.
