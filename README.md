# CL2 Reporting Semantic Layer PoC

PoC reproducible para decidir si Cube Core OSS debe adoptarse como Semantic Layer de CL2 Reporting sobre Trino + Iceberg/S3.

El template de despliegue y el procedimiento operativo estÃ¡n en [docs/runbooks/production-reporting.md](docs/runbooks/production-reporting.md). Valide los manifiestos con `pwsh -File tests/operations/verify-kubernetes-manifests.ps1` (requiere `kubectl` o `kubeconform`).

## Foundation

```powershell
docker compose up -d
```

Crear el bucket `warehouse` en MinIO y ejecutar los SQL de `lakehouse/sql/` contra Trino. Cube estará disponible en `http://localhost:4000` y Trino en `http://localhost:8080`.

La arquitectura y los criterios de decisión están en `docs/prd/` y el plan ejecutable en `docs/superpowers/plans/`.
