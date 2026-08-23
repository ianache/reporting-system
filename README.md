# CL2 Reporting Semantic Layer PoC

PoC reproducible para decidir si Cube Core OSS debe adoptarse como Semantic Layer de CL2 Reporting sobre Trino + Iceberg/S3.

## Foundation

```powershell
docker compose up -d
```

Crear el bucket `warehouse` en MinIO y ejecutar los SQL de `lakehouse/sql/` contra Trino. Cube estará disponible en `http://localhost:4000` y Trino en `http://localhost:8080`.

La arquitectura y los criterios de decisión están en `docs/prd/` y el plan ejecutable en `docs/superpowers/plans/`.
