---
title: "ADR-001: Build vs Adopt para Semantic Layer"
type: ADR
status: proposed
date: 2026-08-22
decision-makers:
  - "Arquitectura CL2"
  - "Equipo de Desarrollo CL2"
consulted:
  - "QA"
  - "Data/Analytics"
informed:
  - "Stakeholders CL2 Reporting"
tags:
  - cl2
  - reporting
  - semantic-layer
  - cube-core
  - architecture
---

# ADR-001: Build vs Adopt para Semantic Layer

## Contexto

CL2 necesita una capa semántica que abstraiga las estructuras físicas Silver/Gold del Lakehouse y exponga conceptos estables de negocio como datasets, dimensiones, métricas, relaciones, filtros y políticas de seguridad.

Construir una Semantic Layer propia implica resolver, además del catálogo de metadatos, compilación de consultas, joins, agregaciones, seguridad semántica, caching, pre-agregaciones, APIs y evolución del modelo.

Cube Core se evalúa como candidato open-source y self-hosted para asumir esas responsabilidades.

## Drivers de decisión

- Reducir time-to-market.
- Evitar construir capacidades semánticas indiferenciadas.
- Mantener aislamiento multitenant.
- Integrar con Trino y el Lakehouse S3/Iceberg.
- Permitir Report Designer propio.
- Reducir lock-in mediante una capa de abstracción CL2.
- Mantener una alternativa viable de Semantic Layer propia.

## Opciones consideradas

### Opción A — Semantic Layer propia

CL2 implementa Semantic Catalog, Dimensions, Metrics, Relationships, Security Policies, Query Planner, SQL Compiler, Cache y optimizaciones.

### Opción B — Cube Core

Cube Core implementa el motor semántico y CL2 conserva el dominio Reporting.

## Decisión candidata

Adoptar **Cube Core como candidato preferente**, condicionado a una PoC arquitectónica.

No se implementará en paralelo una Semantic Layer propia completa.

## Consecuencias positivas

- Menor esfuerzo inicial.
- Modelo semántico, joins y compilación de consultas ya disponibles.
- Posibilidad de caching y pre-agregaciones.
- Base adecuada para consumidores UI y futuros agentes IA.
- Menor mantenimiento de infraestructura semántica desarrollada internamente.

## Consecuencias negativas / riesgos

- Dependencia del DSL y runtime de Cube.
- Necesidad de operar y actualizar Cube Core.
- Riesgo de que alguna capacidad requerida esté fuera de Cube Core OSS.
- Necesidad de validar comportamiento multitenant y rendimiento con telemetría CL2.

## Criterio de aceptación

Este ADR pasará a `accepted` solamente si la PoC demuestra:

1. Cobertura semántica de los casos prioritarios.
2. Aislamiento multitenant sin fugas.
3. Rendimiento aceptable con Cube → Trino → Lakehouse.
4. Capacidades obligatorias disponibles en Cube Core OSS.
5. Desacoplamiento efectivo mediante `SemanticProvider`.
6. Operación viable en Kubernetes/OKE.

## Criterio de rechazo

Cualquier fuga cross-tenant, limitación semántica crítica, agregación incorrecta no mitigable, dependencia comercial obligatoria no aceptable o rendimiento/operación desproporcionados llevará a `rejected`.

## Fallback

Diseñar e implementar `NativeSemanticProvider` usando como entrada el modelo canónico CL2 y los hallazgos de la PoC.
