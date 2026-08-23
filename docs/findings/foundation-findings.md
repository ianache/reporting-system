---
title: "Foundation findings"
date: 2026-08-22
status: preliminary-pass
---

# Foundation findings

## Gate 1 result

**PASS provisional:** `MinIO/Iceberg ← Trino ← Cube Core` funciona con resultados persistidos y consultables.

## Evidence

- `mvn clean verify`: PASS.
- `tests/foundation/verify-trino.ps1`: PASS; Trino leyó 3 filas desde Iceberg/Parquet.
- `tests/foundation/verify-cube.ps1`: PASS; Cube devolvió A11 y A12 para Tenant A.
- `/cubejs-api/v1/meta`: expone `unit_daily_activity` con `total_distance` y dimensiones `tenant_id`/`unit_id`.

## Known limitations

- La composición usa `latest` porque `cubejs/cubestore:1.7.25` no existe como tag. Las versiones internas observadas fueron Cube/Cube Store 1.7.25 y Trino 483.
- El catálogo Iceberg local utiliza `ALLOW_ALL`; la seguridad semántica se valida en Cube y se reforzará con Keycloak/CL2 en la siguiente slice.
- El modelo Foundation aún no cubre relaciones Unit/Trip/Alert ni fan-out.
