---
title: "ADR-003: Cube Core → Trino → S3/Iceberg"
type: ADR
status: proposed
date: 2026-08-22
decision-makers:
  - "Arquitectura CL2"
  - "Data/Analytics"
consulted:
  - "Equipo de Desarrollo CL2"
  - "Infraestructura"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - cube-core
  - trino
  - iceberg
  - s3
  - lakehouse
---

# ADR-003: Cube Core → Trino → S3/Iceberg

## Contexto

La arquitectura analítica base de CL2 propone Kafka, almacenamiento Medallion Bronze/Silver/Gold sobre S3/Parquet, una capa HOT y motores de consulta analítica.

Para Self-Service Reporting se necesita separar claramente el motor semántico del motor físico de consulta.

## Decisión candidata

Adoptar la cadena:

```text
Cube Core
    ↓
Trino
    ↓
S3 + Iceberg
    ↓
Silver / Gold
```

con ClickHouse como candidato para HOT Layer sujeto a PoC.

## Responsabilidades

### Cube Core

- Modelo semántico.
- Dimensions y Measures.
- Relationships/Joins.
- Access Policies.
- Compilación de consultas semánticas.
- Cache.
- Pre-aggregations cuando aporten valor.

### Trino

- SQL distribuido.
- Acceso al Lakehouse.
- Conectividad Iceberg.
- Federación.
- Ejecución física de consultas.

### Lakehouse

- S3 como almacenamiento.
- Parquet como formato de datos.
- Iceberg propuesto para Silver y Gold.
- Gold como Data Products gobernados.

## Gold vs pre-aggregations

Gold no será sustituido por pre-agregaciones de Cube.

- **Gold:** producto de datos gobernado y reutilizable.
- **Cube pre-aggregation:** optimización de serving para patrones concretos de consulta.

## HOT Layer

La PoC comparará:

### Alternativa A
Cube → Trino → Iceberg + ClickHouse.

### Alternativa B
CL2 combina resultados históricos vía Cube/Trino con consultas directas a ClickHouse HOT.

Se preferirá un único camino de consulta si semántica y rendimiento son satisfactorios.

## Consecuencias

- Centraliza ejecución física en Trino.
- Mantiene Cube enfocado en semántica.
- Introduce Iceberg como evolución respecto al diseño original basado directamente en Parquet.
- Añade componentes operativos que deben medirse en la PoC.

## Validación PoC

Medir latencia, bytes/rows escaneados, cache cold/warm, concurrencia, consumo CPU/RAM, comportamiento de pre-agregaciones y operación en Kubernetes.
