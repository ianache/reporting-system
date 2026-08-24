# web-portal

Angular 22 SPA (`apps/web`) + NestJS BFF (`apps/bff`) for CL2 Reporting,
scaffolded per `docs/superpowers/specs/2026-08-23-web-portal-scaffolding-design.md`
and ADR-007/ADR-008/ADR-009 in `../docs/adrs/`.

This milestone renders Catálogo, Designer, Modelo semántico and Evidencia PoC
entirely against in-memory mock data (`libs/web/mock-data`) — no backend
needs to be running. `apps/bff` exists only as a health-check stub; real
Keycloak session handling and calls to `reporting-service` are a separate,
future plan.

## Setup

```bash
pnpm install
```

## Run

```bash
pnpm nx serve web    # Angular dev server, http://localhost:4200
pnpm nx serve bff     # NestJS, http://localhost:3000/health
```

The "POC HARNESS" panel at the bottom of the Designer screen (dev builds
only) lets you force each execution state — warm/cold cache, async,
timeout, provider unavailable, dataset forbidden — without a backend.

## Test

```bash
pnpm nx run-many -t test        # Jest, all apps/libs
pnpm nx e2e web-e2e              # Playwright, against apps/web
```

## Build

```bash
pnpm nx build web --configuration=production
pnpm nx build bff --configuration=production
```

## Project layout

See `docs/superpowers/specs/2026-08-23-web-portal-scaffolding-design.md` for
the full rationale. Summary:

- `apps/web` — the SPA.
- `apps/bff` — NestJS, health check only in this milestone.
- `libs/shared/semantic-types` — TS types mirroring `reporting-service`'s
  canonical `SemanticQuery`/`SemanticResult`/`SemanticDataset` Java records.
- `libs/web/design-tokens` — colors/typography extracted from the original
  mockup (`design-system/project/Plataforma Reporting CL2.dc.html`).
- `libs/web/mock-data` — fixtures and injectable data-source services; the
  seam a future plan will point at a real backend.
- `libs/web/ui` — shared Chip/Badge components.
- `libs/web/feature-catalog`, `feature-designer`, `feature-admin`,
  `feature-evidence` — the four routed screens.
- `libs/web/dev-harness` — the "POC HARNESS" panel, dev-only.
