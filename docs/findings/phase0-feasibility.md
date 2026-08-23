---
title: "Fase 0 — Evidencia de factibilidad Cube Core"
date: 2026-08-22
status: preliminary-pass
---

# Fase 0 — Evidencia de factibilidad

## Objetivo

Validar que Cube Core OSS puede consultar un dataset Iceberg almacenado en MinIO a través de Trino y aplicar aislamiento por `tenant_id` usando un `securityContext` derivado de JWT.

## Laboratorio ejecutado

```text
Cube Core 1.7.25 → Trino 483 → Iceberg REST Catalog → MinIO
                         └→ Parquet
Cube Store 1.7.25 se utilizó para la ejecución en modo producción.
```

El laboratorio reproducible inicial está en `phase0/`; la composición versionada de Foundation está en la raíz del proyecto.

## Dataset

| Tenant | Unidades | Distancia total |
|---|---:|---:|
| TENANT-A | A11, A12 | 30 km |
| TENANT-B | B11 | 99 km |

## Resultados

| Prueba | Resultado |
|---|---|
| Crear schema Iceberg | PASS |
| Crear tabla Iceberg en MinIO | PASS |
| Insertar y leer Parquet mediante Trino | PASS |
| Exponer metadata Cube en `/cubejs-api/v1/meta` | PASS |
| Ejecutar `Total Distance by Unit` desde Cube | PASS |
| JWT de Tenant A devuelve sólo A11/A12 | PASS |
| JWT de Tenant B devuelve sólo B11 | PASS |
| Tenant A fuerza filtro explícito hacia Tenant B | PASS: sin filas |
| Solicitud sin Authorization | PASS: rechazada |

## Correcciones necesarias durante el spike

1. MinIO requirió `path-style access`; sin esa configuración el catálogo REST intentó resolver `warehouse.minio`.
2. Cube para Trino requirió `CUBEJS_DB_PRESTO_CATALOG` y `CUBEJS_DB_SCHEMA`; `CUBEJS_DB_NAME` no era suficiente.
3. El modelo Cube debe vivir bajo `model/**/*.yml`.
4. El modo producción requirió un servicio Cube Store separado.
5. El JWT debe transportar `tenant_id` como claim utilizado por `securityContext`; anidar el objeto `securityContext` produjo un valor `undefined` en esta versión.

## Limitaciones

- Las imágenes están etiquetadas como `latest`; aún no es una prueba reproducible de release.
- No se probó Keycloak real; se utilizó un JWT HS256 firmado con el secreto local de Cube.
- El entorno usa `ALLOW_ALL` en el catálogo Iceberg; la autorización semántica se probó en Cube.
- No se evaluaron todavía joins, fan-out, pre-agregaciones, concurrencia ni rendimiento.

## Decisión de Fase 0

**GO provisional para continuar con la PoC mínima.**

La integración base y el patrón de aislamiento son técnicamente viables. Antes de producción deben fijarse versiones, reemplazar el JWT local por Keycloak/CL2 y repetir las pruebas con joins y escenarios negativos completos.
