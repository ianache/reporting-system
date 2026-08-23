---
title: "ADR-002: Anti-Corruption Layer mediante SemanticProvider"
type: ADR
status: proposed
date: 2026-08-22
decision-makers:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
consulted:
  - "Data/Analytics"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - reporting
  - semantic-provider
  - anti-corruption-layer
  - cube-core
---

# ADR-002: Anti-Corruption Layer mediante SemanticProvider

## Contexto

Persistir `Cube Query JSON`, nombres de cubes o detalles del DSL de Cube dentro de `ReportDefinition` acoplaría el producto CL2 al proveedor semántico.

El Report Designer y el Report Catalog deben permanecer independientes de Cube.

## Decisión

CL2 definirá contratos canónicos propios:

- `ReportDefinition`
- `CanonicalSemanticQuery`
- `SemanticDataset`
- `SemanticDimension`
- `SemanticMetric`
- `SemanticFilter`
- `SemanticSort`
- `SemanticResult`
- `SecurityContext`

y una interfaz:

```text
SemanticProvider

getDatasets()
getDataset(id)
getDimensions(dataset)
getMetrics(dataset)
validate(query, securityContext)
execute(query, securityContext)
explain(query, securityContext)
```

La integración concreta será:

```text
ReportDefinition
      ↓
CanonicalSemanticQuery
      ↓
SemanticProvider
      ↓
CubeSemanticProvider
      ↓
Cube Core
```

## Restricciones

`ReportDefinition` no almacenará:

- SQL.
- Nombres de tablas físicas.
- SQL específico de Trino.
- Cube Query JSON como contrato persistente.
- Identificadores internos de Cube como única identidad funcional.

## Consecuencias positivas

- Reduce lock-in.
- Permite evolucionar Cube sin cambiar el contrato funcional de CL2.
- Permite probar un `MockSemanticProvider`.
- Conserva una ruta futura hacia `NativeSemanticProvider`.

## Consecuencias negativas

- Requiere mantener un modelo canónico y su mapping.
- Puede impedir aprovechar características específicas de Cube si no se extiende cuidadosamente el contrato.
- Introduce una capa adicional de traducción.

## Validación PoC

La PoC deberá ejecutar el mismo `ReportDefinition` contra:

1. `CubeSemanticProvider`.
2. `MockSemanticProvider`.

sin modificar la definición persistida.

Si el cambio de provider obliga a modificar `ReportDefinition`, este ADR se considerará no validado.
