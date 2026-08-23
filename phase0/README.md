# Fase 0 — Smoke test Cube Core

Laboratorio temporal para validar MinIO + Iceberg REST + Trino + Cube Core.

## Arranque

```powershell
docker compose up -d
```

Después se ejecutan las sentencias SQL de `tests.sql` contra Trino y las consultas HTTP contra Cube.
