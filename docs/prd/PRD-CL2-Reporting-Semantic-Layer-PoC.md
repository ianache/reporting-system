---
title: "PRD: PoC Semantic Layer para CL2 Reporting"
version: "0.1"
date: 2026-08-22
status: draft
product: "CL2 / CGo"
initiative: "Self-Service Reporting"
owners:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
related_adrs:
  - "ADR-001"
  - "ADR-002"
  - "ADR-003"
  - "ADR-004"
  - "ADR-005"
tags:
  - cl2
  - reporting
  - poc
  - cube-core
  - trino
  - iceberg
  - semantic-layer
---

# PRD — PoC Semantic Layer para CL2 Reporting

## 1. Propósito

Validar mediante evidencia si Cube Core debe adoptarse como Semantic Layer de la futura plataforma Self-Service Reporting de CL2 frente a construir un motor semántico propio.

La PoC es un laboratorio arquitectónico reproducible. No busca demostrar únicamente que Cube arranca o ejecuta una consulta, sino producir evidencia funcional, de seguridad, rendimiento, operación y desacoplamiento para una decisión **ADOPT / REJECT**.

## 2. Contexto

CL2 necesita evolucionar desde reportes predefinidos hacia una plataforma donde usuarios autorizados creen reportes personalizados sobre datos consolidados en el Lakehouse.

Baseline analítico:

```text
Kafka
  ├── Bronze → Silver → Gold → S3/Parquet
  └── HOT Layer → ClickHouse (candidato)
```

La evolución propuesta incorpora S3/Iceberg y Trino como plataforma física de consulta, con Cube Core como candidato para la capa semántica.

## 3. Problema

El usuario debe trabajar con conceptos como:

- Actividad de Vehículos.
- Vehículo.
- Cliente.
- Fecha.
- Distancia total.
- Velocidad máxima.
- Tiempo detenido.
- Alertas.

No debe conocer SQL, tablas físicas, particiones ni detalles de Trino/Iceberg.

## 4. Pregunta de decisión

> ¿Puede Cube Core proporcionar la Semantic Layer de CL2 Reporting con suficiente capacidad funcional, seguridad multitenant, rendimiento, operabilidad y desacoplamiento como para justificar su adopción frente a construir un motor semántico propio?

## 5. Hipótesis

- **H1 — Semantic Modeling:** Cube Core representa los conceptos telemáticos prioritarios.
- **H2 — Query Abstraction:** CL2 construye consultas mediante un modelo canónico independiente de Cube.
- **H3 — Trino:** Cube opera satisfactoriamente con Cube → Trino → Iceberg/S3.
- **H4 — Multitenancy:** Keycloak → CL2 SecurityContext → Cube Access Policies garantiza aislamiento.
- **H5 — Performance:** la latencia es aceptable para reporting interactivo.
- **H6 — Scale:** soporta concurrencia representativa.
- **H7 — Maintainability:** el modelo evoluciona sin acoplar `ReportDefinition` al DSL/API de Cube.
- **H8 — OSS:** las capacidades obligatorias pueden resolverse con Cube Core OSS self-hosted.

## 6. Alcance

### Incluido

- Canonical Semantic Model.
- `SemanticProvider`.
- `CubeSemanticProvider`.
- `MockSemanticProvider` mínimo para validar desacoplamiento.
- Cube Core OSS.
- Trino.
- S3-compatible storage.
- Iceberg/Parquet.
- Keycloak/JWT.
- Multitenancy.
- Datasets telemáticos.
- Dimensions, metrics y relationships.
- Interactive queries.
- Cache y pre-aggregations.
- Pruebas funcionales, seguridad, rendimiento, carga y resiliencia.
- Despliegue Kubernetes/OKE.
- Observabilidad.
- Informe de hallazgos y ADR final.

### Fuera de alcance

- Report Designer productivo.
- PDF/XLSX productivos.
- Scheduling productivo.
- Email delivery.
- AI Reporting Agent.
- Semantic Layer propia completa.
- Dashboards productivos.

Puede existir una UI mínima o test harness exclusivamente para ejecutar escenarios de la PoC.

## 7. Arquitectura candidata

```text
Test Client
    ↓
CL2 Reporting API
    ↓
ReportDefinition
    ↓
CanonicalSemanticQuery
    ↓
SemanticProvider
    ↓
CubeSemanticProvider
    ↓
Cube Core
    ↓
Trino
   ↙   ↘
S3/Iceberg  ClickHouse HOT
Silver/Gold
```

Cross-cutting:

```text
Keycloak | Vault | OpenTelemetry | Prometheus | Loki | Tempo | Grafana
```

## 8. Principio de desacoplamiento

Ningún `ReportDefinition` persistido dependerá directamente de Cube.

```text
ReportDefinition
      ↓
CanonicalSemanticQuery
      ↓
SemanticProvider
      ↓
CubeSemanticProvider
      ↓
Cube API
```

No se persistirá SQL, nombres físicos ni Cube Query JSON como contrato funcional principal.

## 9. Modelo canónico mínimo

La PoC deberá definir:

- `SemanticDataset`
- `SemanticDimension`
- `SemanticMetric`
- `SemanticRelationship`
- `SemanticFilter`
- `SemanticSort`
- `SemanticTimeDimension`
- `SemanticQuery`
- `SemanticResult`
- `SecurityContext`

Ejemplo:

```json
{
  "dataset": "vehicleActivity",
  "dimensions": [
    "vehicle.plate",
    "calendar.day"
  ],
  "metrics": [
    "distance.total",
    "speed.maximum"
  ],
  "filters": [
    {
      "field": "calendar.date",
      "operator": "BETWEEN",
      "values": ["2026-08-01", "2026-08-31"]
    }
  ],
  "sort": [
    {
      "field": "distance.total",
      "direction": "DESC"
    }
  ]
}
```

## 10. Dataset de validación

Modelo mínimo:

```text
Tenant
  ↓
Distributor
  ↓
Customer
  ↓
Unit
  ├── Location
  ├── Trip
  ├── Event
  └── Alert
```

### Gold: `unit_daily_activity`

- tenant_id
- distributor_id
- customer_id
- unit_id
- date
- distance_km
- max_speed
- avg_speed
- idle_seconds
- event_count
- alert_count

### Gold: `trip_summary`

- tenant_id
- customer_id
- unit_id
- trip_id
- start_time
- end_time
- start_latitude / start_longitude
- end_latitude / end_longitude
- distance_km
- duration_seconds
- max_speed
- avg_speed
- idle_seconds

### Gold: `alert_summary`

- tenant_id
- customer_id
- unit_id
- date
- alert_type
- severity
- alert_count

### Silver: `silver_location_events`

- unit_id
- timestamp
- latitude
- longitude
- speed
- odometer
- engine_status
- attributes

## 11. Modelo semántico mínimo

### Dimensions

- Vehicle.
- Plate.
- Customer.
- Distributor.
- Date.
- Hour.
- Alert Type.
- Severity.

### Metrics

- Total Distance.
- Maximum Speed.
- Average Speed.
- Total Idle Time.
- Trip Count.
- Event Count.
- Alert Count.

## 12. Relaciones

Probar:

```text
Customer
  1:N
   ↓
 Unit
   ├── 1:N → Trip
   ├── 1:N → Event
   └── 1:N → Alert
```

Caso obligatorio: **distancia total + número de alertas por vehículo**, validando ausencia de errores de fan-out/agregación.

## 13. Casos funcionales

### UC-01 — Actividad diaria
Vehicle + Day → Total Distance + Maximum Speed.

### UC-02 — Cliente
Customer → Distance + Trip Count + Alert Count.

### UC-03 — Alertas
Vehicle + Alert Type → Alert Count.

### UC-04 — Conducción
Vehicle → Distance + Maximum Speed + Average Speed + Idle Time + Alert Count.

### UC-05 — Time series
Distance BY day sobre períodos extensos.

### UC-06 — Filtering
Customer = X AND Date BETWEEN A AND B AND Maximum Speed > N.

## 14. Seguridad multitenant

Ejemplo:

```text
Tenant A
 ├── Customer A1
 │    ├── Unit A11
 │    └── Unit A12
 └── Customer A2
      └── Unit A21

Tenant B
 └── Customer B1
      └── Unit B11
```

Un usuario con `tenant=A` y `customers=[A1]` puede ver A11/A12, nunca A21/B11.

### SecurityContext canónico

```json
{
  "tenantId": "TENANT-A",
  "userId": "USER-123",
  "roles": ["REPORT_VIEWER"],
  "distributorIds": ["DIST-01"],
  "customerIds": ["CUSTOMER-A1"],
  "unitIds": []
}
```

## 15. Pruebas de seguridad obligatorias

| Prueba | Resultado esperado |
|---|---|
| Tenant A → datos A | PASS |
| Tenant A → datos B | DENY |
| Customer A1 → A11 | PASS |
| Customer A1 → A21 | DENY |
| Customer A1 → B11 | DENY |
| Dataset permitido | PASS |
| Dataset prohibido | DENY |
| Métrica permitida | PASS |
| Métrica prohibida | DENY |
| Request manipulado | DENY |
| SecurityContext ausente/inválido | DENY |

Una fuga cross-tenant es criterio de rechazo arquitectónico.

## 16. Performance benchmark

### P1 — Simple aggregate
1 tenant, 1 customer, 30 días, 1 métrica.

### P2 — Typical interactive
1 tenant, 50 unidades, 30 días, 5 dimensiones, 5 métricas.

### P3 — Large historical
500 unidades, 12 meses.

### P4 — Complex joins
Vehicle + Trips + Alerts + Customer.

### P5 — High cardinality
Unit + timestamp.

### Targets iniciales

Interactive:
- P50 ≤ 2 s.
- P95 ≤ 5 s.

Standard:
- P95 ≤ 10 s.

Consultas que excedan los límites se clasificarán como candidatas a ejecución asíncrona.

## 17. Cache benchmark

Ejecutar cada escenario en modo:

- Cold.
- Warm.

Registrar:

- Latencia Cube.
- Latencia Trino.
- Rows/bytes scanned.
- Cache hit/miss.
- CPU.
- RAM.

## 18. Pre-aggregation benchmark

Comparar:

```text
Gold → Cube → Query
```

contra:

```text
Gold → Cube Pre-Aggregation → Query
```

Medir latencia, CPU, memoria, almacenamiento, refresh time y complejidad operativa.

## 19. Volumetría

### S — Functional
10 unidades, 7 días.

### M — Representative
1.000 unidades, 90 días.

### L — Stress
10.000+ unidades, 12 meses.

Los datos de posiciones deben tener suficiente volumen para evaluar partition pruning, Iceberg y Trino.

## 20. Concurrencia

Probar al menos:

- 1
- 10
- 25
- 50
- 100

queries/usuarios concurrentes, adaptando el techo a la infraestructura PoC.

Medir throughput, P50/P95/P99, error rate, CPU/RAM y queueing.

## 21. Observabilidad

Cada request debe correlacionar:

- trace_id
- tenant_id
- report/query id
- Cube query
- Trino query_id
- duration
- rows returned
- bytes scanned
- cache status
- status

Stack objetivo:

```text
OpenTelemetry
  ├── Prometheus
  ├── Loki
  └── Tempo
       ↓
     Grafana
```

## 22. Deployment

PoC containerizada en Kubernetes/OKE:

```text
reporting-api
cube-core
cube-store       [si resulta requerido]
trino
clickhouse       [experimento HOT]
redis            [si resulta requerido]
observability
```

## 23. Test del Anti-Corruption Layer

Implementar:

- `SemanticProvider`.
- `CubeSemanticProvider`.
- `MockSemanticProvider`.

El mismo `ReportDefinition` debe ejecutarse sin modificación contra ambos providers. Si no es posible, ADR-002 no queda validado.

## 24. Versionado semántico

Probar:

- V1: `distance.total`.
- V2: agregar `distance.averageDaily`.
- V3: deprecar/renombrar una métrica.

Verificar comportamiento de `ReportDefinition` previamente almacenados y definir estrategia explícita de compatibilidad/migración.

## 25. Resiliencia

Simular:

- Cube unavailable.
- Trino unavailable.
- S3 unavailable.
- Query timeout.
- Invalid semantic query.
- Resource limit.
- Cube restart.

La API debe responder con errores controlados, tipados y observables.

## 26. Experimento HOT

Comparar:

### A
Cube → Trino → Iceberg + ClickHouse.

### B
Reporting Service → Cube/Trino/Iceberg y consulta HOT separada → merge.

Preferir A si rendimiento y semántica son adecuados.

## 27. Validación Cube Core OSS

Completar durante la PoC:

| Capability | Core OSS | Required | Result |
|---|---|---|---|
| Dimensions | TBD | YES | |
| Measures | TBD | YES | |
| Joins | TBD | YES | |
| Views | TBD | YES | |
| Access Policies | TBD | YES | |
| Trino | TBD | YES | |
| Cache | TBD | YES | |
| Pre-aggregations | TBD | YES | |
| Multitenancy pattern | TBD | YES | |
| Kubernetes | TBD | YES | |
| Observability | TBD | YES | |

La validación debe usar exclusivamente Cube Core OSS y registrar cualquier dependencia comercial.

## 28. Entregables

```text
01-architecture/
02-adrs/
03-infrastructure/
04-lakehouse/
05-semantic-model/
06-reporting-service/
07-tests/
08-benchmarks/
09-findings/
10-decision/
```

Entregables mínimos:

- Arquitectura reproducible.
- ADR-001 a ADR-005.
- Infraestructura Docker/Kubernetes.
- Esquemas Iceberg y seed/generador de datos.
- Modelo semántico canónico.
- Modelos Cube.
- Reporting API PoC.
- Suites funcionales/security/performance/resilience.
- Resultados de benchmark.
- `cube-core-evaluation.md`.
- `gaps.md`.
- `operational-findings.md`.
- ADR final ADOPT/REJECT.

## 29. Definition of Done

La PoC termina cuando existe evidencia sobre:

- Capacidad semántica.
- Joins/agregaciones.
- Seguridad.
- Multitenancy.
- Performance.
- Caching.
- Pre-aggregations.
- Versionado.
- Observabilidad.
- Resiliencia.
- Operación.
- Desacoplamiento.
- Limitaciones OSS.

No termina únicamente porque Cube pueda ejecutar una consulta sobre Trino.

## 30. Criterios PASS

Recomendar **ADOPT Cube Core** si:

1. Representa los casos semánticos prioritarios.
2. No existen errores no mitigables de agregación/joins.
3. Todas las pruebas de aislamiento multitenant son satisfactorias.
4. Cube Core OSS contiene las capacidades obligatorias.
5. Cube → Trino → Lakehouse cumple objetivos razonables de rendimiento.
6. Escala adecuadamente bajo concurrencia.
7. `SemanticProvider` desacopla CL2.
8. Operación en Kubernetes resulta viable.
9. Existe estrategia manejable de versionado.
10. El coste de integración/mantenimiento es claramente inferior a construir el motor equivalente.

## 31. Criterios FAIL

Recomendar **REJECT Cube Core** ante blockers como:

- Cross-tenant data leakage.
- Limitación semántica crítica.
- Agregaciones incorrectas no mitigables.
- Capacidad obligatoria sólo comercial y no aceptable.
- Performance inaceptable sin mitigación viable.
- Imposibilidad razonable de aislar Cube mediante `SemanticProvider`.
- Complejidad operativa desproporcionada.
- Incapacidad crítica para evolucionar/versionar modelos.

## 32. Gate de decisión

```text
PoC
 ↓
Functional + Security
Performance + Operations
 ↓
Evaluation Report
 ↓
┌─────────────┴─────────────┐
ADOPT                     REJECT
 ↓                          ↓
Cube Core               Native
Semantic Provider       Semantic Layer
 ↓
Production Design
```

## 33. Plan por vertical slices

### Slice 1 — Foundation
S3/Iceberg → Trino → Cube.

### Slice 2 — Semantic
Canonical Model → SemanticProvider → Cube Adapter → Unit/Trip/Alert.

### Slice 3 — Security
Keycloak → SecurityContext → Cube; pruebas negativas de aislamiento.

### Slice 4 — Performance & Operations
Load, cache, pre-aggregations, concurrency, observability y resilience.

### Slice 5 — Decision
Evidence → Scorecard → Gaps → Final ADR.

## 34. Resultado esperado

Un laboratorio arquitectónico reproducible que produzca evidencia suficiente para decidir el motor semántico sobre el que posteriormente se diseñará y construirá el Report Designer de CL2.
