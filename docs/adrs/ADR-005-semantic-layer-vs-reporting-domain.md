---
title: "ADR-005: Separación entre Semantic Layer y Reporting Domain"
type: ADR
status: proposed
date: 2026-08-22
decision-makers:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
consulted:
  - "Data/Analytics"
  - "QA"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - reporting
  - cube-core
  - bounded-context
---

# ADR-005: Separación entre Semantic Layer y Reporting Domain

## Contexto

Cube Core puede resolver una parte importante de la capa semántica, pero no debe convertirse en el dominio Reporting de CL2.

La experiencia de usuario, persistencia de definiciones, ejecución asíncrona, exportación y gobierno funcional son capacidades propias del producto CL2.

## Decisión

### Ownership de CL2

- Report Designer.
- Report Viewer.
- `ReportDefinition`.
- Report Catalog.
- Versionado de reportes.
- Preferencias y visualizaciones.
- Sharing.
- Scheduling.
- Report Jobs.
- Ejecución asíncrona.
- CSV/XLSX/PDF.
- Artifact Store.
- Notificaciones.
- Auditoría funcional.
- Cuotas.
- Integración con Keycloak.

### Ownership de Cube Core

- Semantic Model.
- Dimensions.
- Measures.
- Relationships.
- Semantic Access Policies.
- Query compilation.
- Cache.
- Pre-aggregations.

## Límite arquitectónico

```text
CL2 Reporting Domain
        ↓
Canonical Semantic Query
        ↓
SemanticProvider
        ↓
Cube Core
        ↓
Trino
```

Cube Core será tratado como infraestructura/plataforma semántica sustituible detrás del adapter.

## Consecuencias

- CL2 conserva el valor diferencial del producto.
- Se evita que decisiones de Cube condicionen Report Designer y Report Catalog.
- Se facilita una futura capacidad de AI Reporting sobre el mismo contrato semántico.
- Se requiere gobernar claramente la frontera entre metadata funcional y metadata semántica.
