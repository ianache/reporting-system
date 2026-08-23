# CL2 Reporting Semantic Layer PoC

PoC reproducible para decidir si Cube Core OSS debe adoptarse como Semantic Layer de CL2 Reporting sobre Trino + Iceberg/S3.

El template de despliegue y el procedimiento operativo estÃ¡n en [docs/runbooks/production-reporting.md](docs/runbooks/production-reporting.md). Valide los manifiestos con `pwsh -File tests/operations/verify-kubernetes-manifests.ps1` (requiere `kubectl` o `kubeconform`).

## Semantic evaluation evidence

Validate the versioned semantic-evaluation fixture:

```powershell
powershell -File tests/evaluation/run-semantic-evaluation.ps1 -ValidateFixture
```

For a live evaluation, set `REPORTING_TOKEN` and optionally
`REPORTING_BASE_URL` (default `http://localhost:8090`) before running the same
command without `-ValidateFixture`. Fixture validation is available evidence;
live evaluation remains unobserved until it is run against an authenticated,
reachable service. See [AI readiness findings](docs/findings/ai-readiness-findings.md).

## Foundation

```powershell
docker compose up -d
```

Crear el bucket `warehouse` en MinIO y ejecutar los SQL de `lakehouse/sql/` contra Trino. Cube estará disponible en `http://localhost:4000` y Trino en `http://localhost:8080`.

La arquitectura y los criterios de decisión están en `docs/prd/` y el plan ejecutable en `docs/superpowers/plans/`.
