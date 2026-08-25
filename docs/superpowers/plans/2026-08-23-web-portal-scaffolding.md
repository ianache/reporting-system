# Web Portal Scaffolding Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up `web-portal/` as an Nx (pnpm) workspace containing an Angular 22 SPA (`apps/web`) and a minimal NestJS BFF (`apps/bff`), and port the four non-mobile screens of `design-system/project/Plataforma Reporting CL2.dc.html` (Catálogo, Designer, Modelo semántico, Evidencia PoC) against in-memory mock data, so the app is fully navigable and testable with no backend running.

**Architecture:** Nx integrated monorepo. `apps/web` renders four feature libs (`feature-catalog`, `feature-designer`, `feature-admin`, `feature-evidence`) built from a shared `ui` lib (Chip, Badge) and `design-tokens` lib (colors/typography). All data flows through injectable data-source interfaces implemented today by `libs/web/mock-data`; `apps/bff` exists only as a health-check stub so the two-app shape from ADR-007 is already in place. `libs/shared/semantic-types` mirrors `reporting-service`'s canonical Java records so the Designer's query model matches the real contract from day one.

**Tech Stack:** Nx, pnpm, Angular 22 (standalone components, signals), NestJS, Jest, Playwright, SCSS.

**Spec:** `docs/superpowers/specs/2026-08-23-web-portal-scaffolding-design.md`

## Global Constraints

- Package manager: pnpm. Monorepo tool: Nx. Workspace root: `web-portal/` at the repo root.
- Frontend: Angular 22, standalone components, `signals`/`computed` for state — no NgRx.
- BFF: NestJS, health-check only in this plan — no OIDC session, no token relay, no calls to `reporting-service` (that is a separate future plan per ADR-007).
- No real HTTP calls to any backend in this plan. All screens read from `libs/web/mock-data` via injectable data-source interfaces so a later plan can swap the implementation without touching feature components.
- Folder/module names in English; UI copy in Spanish, matching the mockup — no i18n library.
- Unit tests: Jest (Nx default). E2E: Playwright (Nx default) against `apps/web`, no Docker Compose required.
- `libs/web/dev-harness` (the "POC HARNESS" panel) is dev-only and must not be eagerly bundled into the production build of `apps/web`.
- Canonical types in `libs/shared/semantic-types` must mirror the current `reporting-service` records field-for-field:
  `SemanticDimension(id)`, `SemanticMetric(id)`, `SemanticFilter(field, operator, values)`, `FilterOperator = EQUALS | BETWEEN | GREATER_THAN | LESS_THAN`, `SemanticSort(field, direction)`, `SortDirection = ASC | DESC`, `SemanticQuery(dataset, dimensions, metrics, filters, sorts)`, `SemanticResult(columns, rows)`, `SemanticDataset(id, dimensions, metrics)`.
- Mobile screen is out of scope (ADR-009). "Evidencia PoC" and "Modelo semántico" are read-only, mock-data-driven screens.

---

## Task 1: Scaffold the Nx pnpm workspace with the Angular `web` app

**Files:**
- Create: `web-portal/` (entire Nx workspace, generated)
- Verify: `web-portal/apps/web/`, `web-portal/apps/web-e2e/`

**Interfaces:**
- Produces: a working Nx workspace at repo root `web-portal/`, with `pnpm nx serve web` and `pnpm nx e2e web-e2e` both runnable from `web-portal/`.

- [ ] **Step 1: Generate the workspace**

Run from the repo root:

```bash
pnpm dlx create-nx-workspace@latest web-portal \
  --preset=angular-monorepo \
  --appName=web \
  --style=scss \
  --routing=true \
  --standalone=true \
  --e2eTestRunner=playwright \
  --packageManager=pnpm \
  --no-interactive
```

- [ ] **Step 2: Verify the generated layout**

```bash
cd web-portal
ls apps
```

Expected: `web` and `web-e2e` directories exist. If Nx placed the app at the workspace root instead of under `apps/`, move it:

```bash
git mv web apps/web
git mv web-e2e apps/web-e2e
```

and update the `"root"`/`"sourceRoot"` paths in the moved projects' `project.json` files to match the new location.

- [ ] **Step 3: Verify Angular major version is 22**

```bash
grep '"@angular/core"' package.json
```

Expected: version starts with `22.`. If it doesn't, stop and report — this plan assumes Angular 22 per the org standard confirmed for this project; do not proceed on a different major version without checking with the user.

- [ ] **Step 4: Run the default app and e2e test to confirm the workspace boots**

```bash
pnpm nx build web
pnpm nx e2e web-e2e
```

Expected: both commands succeed (the default Nx welcome page and its default e2e test pass).

- [ ] **Step 5: Commit**

```bash
git add web-portal
git commit -m "chore(web-portal): scaffold Nx workspace with Angular web app"
```

---

## Task 2: Add the NestJS `bff` app with a health-check endpoint

**Files:**
- Create: `web-portal/apps/bff/src/app/health.controller.ts`
- Create: `web-portal/apps/bff/src/app/health.controller.spec.ts`
- Modify: `web-portal/apps/bff/src/app/app.module.ts`

**Interfaces:**
- Produces: `GET /health` on the `bff` app returning `{ "status": "ok" }` with HTTP 200.

- [ ] **Step 1: Add the Nest plugin and generate the app**

```bash
cd web-portal
pnpm add -D @nx/nest
pnpm nx g @nx/nest:application bff --directory=apps/bff --no-interactive
```

- [ ] **Step 2: Verify the generated layout**

```bash
ls apps/bff/src/app
```

Expected: `app.module.ts`, `app.controller.ts`, `app.service.ts` (default Nest scaffold files) exist.

- [ ] **Step 3: Write the failing test for the health controller**

Create `web-portal/apps/bff/src/app/health.controller.spec.ts`:

```typescript
import { Test } from '@nestjs/testing';
import { HealthController } from './health.controller';

describe('HealthController', () => {
  let controller: HealthController;

  beforeEach(async () => {
    const module = await Test.createTestingModule({
      controllers: [HealthController],
    }).compile();

    controller = module.get(HealthController);
  });

  it('returns ok status', () => {
    expect(controller.check()).toEqual({ status: 'ok' });
  });
});
```

- [ ] **Step 4: Run it to confirm it fails**

```bash
pnpm nx test bff
```

Expected: FAIL — `Cannot find module './health.controller'`.

- [ ] **Step 5: Implement the health controller**

Create `web-portal/apps/bff/src/app/health.controller.ts`:

```typescript
import { Controller, Get, HttpCode } from '@nestjs/common';

export interface HealthStatus {
  status: 'ok';
}

@Controller('health')
export class HealthController {
  @Get()
  @HttpCode(200)
  check(): HealthStatus {
    return { status: 'ok' };
  }
}
```

- [ ] **Step 6: Register the controller**

Modify `web-portal/apps/bff/src/app/app.module.ts` to add `HealthController` to the module's `controllers` array (alongside the default-generated `AppController`, which can stay or be removed — remove it and its spec/service files if unused, to keep the app minimal per this plan's scope).

- [ ] **Step 7: Run the test to confirm it passes**

```bash
pnpm nx test bff
```

Expected: PASS.

- [ ] **Step 8: Run the app and confirm the endpoint responds**

```bash
pnpm nx serve bff &
sleep 3
curl -i http://localhost:3000/health
kill %1
```

Expected: `HTTP/1.1 200 OK` with body `{"status":"ok"}`.

- [ ] **Step 9: Commit**

```bash
git add apps/bff
git commit -m "feat(bff): add health check endpoint"
```

---

## Task 3: `libs/shared/semantic-types` — canonical query/result types

**Files:**
- Create: `web-portal/libs/shared/semantic-types/src/lib/semantic-query.ts`
- Create: `web-portal/libs/shared/semantic-types/src/lib/semantic-result.ts`
- Create: `web-portal/libs/shared/semantic-types/src/lib/semantic-dataset.ts`
- Create: `web-portal/libs/shared/semantic-types/src/index.ts`
- Test: `web-portal/libs/shared/semantic-types/src/lib/semantic-types.spec.ts`

**Interfaces:**
- Produces (import path `@web-portal/shared/semantic-types`): `SemanticDimension { id: string }`, `SemanticMetric { id: string }`, `FilterOperator = 'EQUALS' | 'BETWEEN' | 'GREATER_THAN' | 'LESS_THAN'`, `SemanticFilter { field: string; operator: FilterOperator; values: string[] }`, `SortDirection = 'ASC' | 'DESC'`, `SemanticSort { field: string; direction: SortDirection }`, `SemanticQuery { dataset: string; dimensions: SemanticDimension[]; metrics: SemanticMetric[]; filters: SemanticFilter[]; sorts: SemanticSort[] }`, `SemanticResult { columns: string[]; rows: Record<string, unknown>[] }`, `SemanticDataset { id: string; dimensions: SemanticDimension[]; metrics: SemanticMetric[] }`.

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/js:lib semantic-types \
  --directory=libs/shared/semantic-types \
  --bundler=none \
  --unitTestRunner=jest \
  --importPath=@web-portal/shared/semantic-types \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/shared/semantic-types/src/lib/semantic-types.spec.ts`:

```typescript
import { SemanticQuery, SemanticResult, SemanticDataset } from './semantic-query';
import type { SemanticDataset as Dataset } from './semantic-dataset';

describe('semantic-types', () => {
  it('constructs a SemanticQuery matching the reporting-service SemanticQuery record shape', () => {
    const query: SemanticQuery = {
      dataset: 'vehicleActivity',
      dimensions: [{ id: 'vehicle.plate' }],
      metrics: [{ id: 'distance.total' }],
      filters: [{ field: 'customer.id', operator: 'EQUALS', values: ['CUSTOMER-A1'] }],
      sorts: [{ field: 'distance.total', direction: 'DESC' }],
    };

    expect(query.dataset).toBe('vehicleActivity');
    expect(query.filters[0].operator).toBe('EQUALS');
    expect(query.sorts[0].direction).toBe('DESC');
  });

  it('constructs a SemanticResult matching the reporting-service SemanticResult record shape', () => {
    const result: SemanticResult = {
      columns: ['vehicle.plate', 'distance.total'],
      rows: [{ 'vehicle.plate': 'ABC-1234', 'distance.total': 412.4 }],
    };

    expect(result.columns).toHaveLength(2);
    expect(result.rows[0]['vehicle.plate']).toBe('ABC-1234');
  });
});
```

Note: this test imports `SemanticDataset` from `./semantic-dataset` as an unused type-only import to force a compile error if that file doesn't exist yet — remove the unused import once Step 3 creates real usage elsewhere, or keep it as a compile-time smoke check. Simplify the test file to only import what's under test if the linter flags unused imports.

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test shared-semantic-types
```

Expected: FAIL — cannot find module `./semantic-query`.

- [ ] **Step 4: Implement the types**

Create `web-portal/libs/shared/semantic-types/src/lib/semantic-query.ts`:

```typescript
export interface SemanticDimension {
  id: string;
}

export interface SemanticMetric {
  id: string;
}

export type FilterOperator = 'EQUALS' | 'BETWEEN' | 'GREATER_THAN' | 'LESS_THAN';

export interface SemanticFilter {
  field: string;
  operator: FilterOperator;
  values: string[];
}

export type SortDirection = 'ASC' | 'DESC';

export interface SemanticSort {
  field: string;
  direction: SortDirection;
}

export interface SemanticQuery {
  dataset: string;
  dimensions: SemanticDimension[];
  metrics: SemanticMetric[];
  filters: SemanticFilter[];
  sorts: SemanticSort[];
}
```

Create `web-portal/libs/shared/semantic-types/src/lib/semantic-result.ts`:

```typescript
export interface SemanticResult {
  columns: string[];
  rows: Record<string, unknown>[];
}
```

Create `web-portal/libs/shared/semantic-types/src/lib/semantic-dataset.ts`:

```typescript
import { SemanticDimension, SemanticMetric } from './semantic-query';

export interface SemanticDataset {
  id: string;
  dimensions: SemanticDimension[];
  metrics: SemanticMetric[];
}
```

Update `web-portal/libs/shared/semantic-types/src/index.ts`:

```typescript
export * from './lib/semantic-query';
export * from './lib/semantic-result';
export * from './lib/semantic-dataset';
```

Update the spec file's import to `import { SemanticDataset } from './semantic-dataset';` (drop the unused-alias workaround from Step 2) and add one assertion using it:

```typescript
it('constructs a SemanticDataset matching the reporting-service SemanticDataset record shape', () => {
  const dataset: SemanticDataset = {
    id: 'vehicleActivity',
    dimensions: [{ id: 'unit.id' }],
    metrics: [{ id: 'distance.total' }],
  };
  expect(dataset.id).toBe('vehicleActivity');
});
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test shared-semantic-types
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add libs/shared/semantic-types
git commit -m "feat(semantic-types): mirror reporting-service canonical query/result records"
```

---

## Task 4: `libs/web/design-tokens` — colors and typography from the mockup

**Files:**
- Create: `web-portal/libs/web/design-tokens/src/lib/tokens.ts`
- Create: `web-portal/libs/web/design-tokens/src/lib/tokens.scss`
- Create: `web-portal/libs/web/design-tokens/src/index.ts`
- Test: `web-portal/libs/web/design-tokens/src/lib/tokens.spec.ts`

**Interfaces:**
- Produces (import path `@web-portal/design-tokens`): a `tokens` TS object with `color` and `font` keys, plus a `tokens.scss` partial exporting the same values as CSS custom properties on `:root`.

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/js:lib design-tokens \
  --directory=libs/web/design-tokens \
  --bundler=none \
  --unitTestRunner=jest \
  --importPath=@web-portal/design-tokens \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/design-tokens/src/lib/tokens.spec.ts`:

```typescript
import { tokens } from './tokens';

describe('tokens', () => {
  it('exposes the mockup accent color', () => {
    expect(tokens.color.accent).toBe('#6E1F26');
  });

  it('exposes the mockup base background color', () => {
    expect(tokens.color.background).toBe('#EDE9E0');
  });

  it('exposes the two mockup font families', () => {
    expect(tokens.font.sans).toContain('Archivo');
    expect(tokens.font.mono).toContain('Roboto Mono');
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test design-tokens
```

Expected: FAIL — cannot find module `./tokens`.

- [ ] **Step 4: Implement the tokens**

Create `web-portal/libs/web/design-tokens/src/lib/tokens.ts`, values taken directly from the inline styles in `design-system/project/Plataforma Reporting CL2.dc.html`:

```typescript
export const tokens = {
  color: {
    background: '#EDE9E0',
    surface: '#FFFDF9',
    surfaceMuted: '#F5F1E8',
    border: '#D6CFC1',
    borderMuted: '#E4DED2',
    inputBorder: '#C4BCAC',
    textPrimary: '#17140F',
    textSecondary: '#6B6459',
    textMuted: '#8A8177',
    accent: '#6E1F26',
    accentHover: '#8A2932',
    accentSoft: '#C6A08A',
    success: '#3A6B4A',
    warning: '#8A6B2A',
    darkSurface: '#17140F',
    darkBorder: '#3A342B',
    darkTextMuted: '#BDB4A6',
    darkTextAccent: '#C6A08A',
  },
  font: {
    sans: "'Archivo', sans-serif",
    mono: "'Roboto Mono', monospace",
  },
} as const;

export type Tokens = typeof tokens;
```

Create `web-portal/libs/web/design-tokens/src/lib/tokens.scss`:

```scss
:root {
  --color-background: #EDE9E0;
  --color-surface: #FFFDF9;
  --color-surface-muted: #F5F1E8;
  --color-border: #D6CFC1;
  --color-border-muted: #E4DED2;
  --color-input-border: #C4BCAC;
  --color-text-primary: #17140F;
  --color-text-secondary: #6B6459;
  --color-text-muted: #8A8177;
  --color-accent: #6E1F26;
  --color-accent-hover: #8A2932;
  --color-accent-soft: #C6A08A;
  --color-success: #3A6B4A;
  --color-warning: #8A6B2A;
  --color-dark-surface: #17140F;
  --color-dark-border: #3A342B;
  --color-dark-text-muted: #BDB4A6;
  --color-dark-text-accent: #C6A08A;

  --font-sans: 'Archivo', sans-serif;
  --font-mono: 'Roboto Mono', monospace;
}
```

Update `web-portal/libs/web/design-tokens/src/index.ts`:

```typescript
export * from './lib/tokens';
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test design-tokens
```

Expected: PASS.

- [ ] **Step 6: Wire the SCSS tokens globally**

Modify `web-portal/apps/web/src/styles.scss` to add at the top:

```scss
@use '../../../libs/web/design-tokens/src/lib/tokens.scss';

html, body {
  margin: 0;
  padding: 0;
  background: var(--color-background);
  font-family: var(--font-sans);
  color: var(--color-text-primary);
}
```

- [ ] **Step 7: Commit**

```bash
git add libs/web/design-tokens apps/web/src/styles.scss
git commit -m "feat(design-tokens): extract mockup palette and typography as tokens"
```

---

## Task 5: `libs/web/mock-data` — fixtures and data-source services

**Files:**
- Create: `web-portal/libs/web/mock-data/src/lib/fixtures.ts`
- Create: `web-portal/libs/web/mock-data/src/lib/semantic-catalog.service.ts`
- Create: `web-portal/libs/web/mock-data/src/lib/semantic-query.service.ts`
- Create: `web-portal/libs/web/mock-data/src/lib/reports.service.ts`
- Create: `web-portal/libs/web/mock-data/src/index.ts`
- Test: `web-portal/libs/web/mock-data/src/lib/semantic-catalog.service.spec.ts`
- Test: `web-portal/libs/web/mock-data/src/lib/semantic-query.service.spec.ts`
- Test: `web-portal/libs/web/mock-data/src/lib/reports.service.spec.ts`

**Interfaces:**
- Consumes: `SemanticQuery`, `SemanticResult`, `SemanticDataset`, `SemanticDimension`, `SemanticMetric` from `@web-portal/shared/semantic-types` (Task 3).
- Produces (import path `@web-portal/mock-data`):
  - `CatalogDataset extends SemanticDataset { label: string; dimensions: CatalogDimension[]; metrics: CatalogMetric[] }`, `CatalogDimension extends SemanticDimension { label: string }`, `CatalogMetric extends SemanticMetric { label: string }`.
  - `SemanticCatalogService` (Angular `@Injectable({ providedIn: 'root' })`) with `listDatasets(): Promise<CatalogDataset[]>`.
  - `ReportSummary { id: string; name: string; dataset: string; updatedLabel: string; author: string; version: string; scope: 'mine' | 'shared' }` and `ReportsService` with `list(scope: 'mine' | 'shared'): Promise<ReportSummary[]>`.
  - `TypedError { code: string; httpStatus: string; title: string; body: string; trace: string }`, `ERROR_FIXTURES: Record<'timeout' | 'provider-unavailable' | 'forbidden', TypedError>`.
  - `SemanticQueryService` with `execute(query: SemanticQuery, options?: { cacheHit?: boolean }): Promise<{ result: SemanticResult; latencyLabel: string; cache: 'hit' | 'miss' }>`.
  - `hypothesisFixtures: { id: string; label: string; state: string }[]` and `scenarioFixtures: { id: string; coldSeconds: number; warmSeconds: number }[]` (for the Evidencia PoC screen).
  - `adminDimensionFixtures` and `adminMetricFixtures: { name: string; mapping: string; state: 'activo' | 'borrador' }[]` (for the Modelo semántico screen).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/js:lib mock-data \
  --directory=libs/web/mock-data \
  --bundler=none \
  --unitTestRunner=jest \
  --importPath=@web-portal/mock-data \
  --no-interactive
pnpm add -D @nx/angular
```

`@nx/angular` is added here (if not already present from Task 1) because this lib's services use `@Injectable`.

- [ ] **Step 2: Write the failing tests**

Create `web-portal/libs/web/mock-data/src/lib/semantic-catalog.service.spec.ts`:

```typescript
import { SemanticCatalogService } from './semantic-catalog.service';

describe('SemanticCatalogService', () => {
  it('lists the three mockup datasets with their dimensions and metrics', async () => {
    const service = new SemanticCatalogService();
    const datasets = await service.listDatasets();

    expect(datasets.map((d) => d.id)).toEqual(['vehicleActivity', 'tripSummary', 'alertSummary']);
    const vehicleActivity = datasets[0];
    expect(vehicleActivity.dimensions.map((d) => d.id)).toContain('vehicle.plate');
    expect(vehicleActivity.metrics.map((m) => m.id)).toContain('distance.total');
  });
});
```

Create `web-portal/libs/web/mock-data/src/lib/reports.service.spec.ts`:

```typescript
import { ReportsService } from './reports.service';

describe('ReportsService', () => {
  it('lists 4 "mine" reports and 3 "shared" reports', async () => {
    const service = new ReportsService();

    expect(await service.list('mine')).toHaveLength(4);
    expect(await service.list('shared')).toHaveLength(3);
  });
});
```

Create `web-portal/libs/web/mock-data/src/lib/semantic-query.service.spec.ts`:

```typescript
import { SemanticQueryService } from './semantic-query.service';
import { SemanticQuery } from '@web-portal/shared/semantic-types';

describe('SemanticQueryService', () => {
  const query: SemanticQuery = {
    dataset: 'vehicleActivity',
    dimensions: [{ id: 'vehicle.plate' }],
    metrics: [{ id: 'distance.total' }],
    filters: [],
    sorts: [],
  };

  it('resolves a SemanticResult with one column per selected dimension/metric', async () => {
    const service = new SemanticQueryService();
    const { result, cache } = await service.execute(query, { cacheHit: false });

    expect(result.columns).toEqual(['vehicle.plate', 'distance.total']);
    expect(result.rows.length).toBeGreaterThan(0);
    expect(cache).toBe('miss');
  });

  it('reports cache hit when requested', async () => {
    const service = new SemanticQueryService();
    const { cache, latencyLabel } = await service.execute(query, { cacheHit: true });

    expect(cache).toBe('hit');
    expect(latencyLabel).toBe('0,31 s');
  });
});
```

- [ ] **Step 3: Run the tests to verify they fail**

```bash
pnpm nx test mock-data
```

Expected: FAIL — cannot find the service modules.

- [ ] **Step 4: Implement the fixtures**

Create `web-portal/libs/web/mock-data/src/lib/fixtures.ts`, transcribed from the `DIMS`/`METRICS`/`DATASETS`/`BASE`/`ERRORS`/`HYP`/`SCEN`/catalog arrays in `design-system/project/Plataforma Reporting CL2.dc.html`:

```typescript
import { SemanticDimension, SemanticMetric } from '@web-portal/shared/semantic-types';

export interface CatalogDimension extends SemanticDimension {
  label: string;
}

export interface CatalogMetric extends SemanticMetric {
  label: string;
}

export interface CatalogDataset {
  id: string;
  label: string;
  dimensions: CatalogDimension[];
  metrics: CatalogMetric[];
}

export const DIMENSION_FIXTURES: CatalogDimension[] = [
  { id: 'vehicle.plate', label: 'Matrícula' },
  { id: 'calendar.day', label: 'Día' },
  { id: 'customer.name', label: 'Cliente' },
  { id: 'distributor.name', label: 'Distribuidor' },
  { id: 'alert.type', label: 'Tipo de alerta' },
  { id: 'alert.severity', label: 'Severidad' },
];

export const METRIC_FIXTURES: CatalogMetric[] = [
  { id: 'distance.total', label: 'Distancia total' },
  { id: 'speed.maximum', label: 'Velocidad máxima' },
  { id: 'speed.average', label: 'Velocidad media' },
  { id: 'idle.totalTime', label: 'Tiempo detenido' },
  { id: 'trip.count', label: 'Viajes' },
  { id: 'alert.count', label: 'Alertas' },
];

export const DATASET_FIXTURES: CatalogDataset[] = [
  {
    id: 'vehicleActivity',
    label: 'Actividad de vehículos',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
  {
    id: 'tripSummary',
    label: 'Viajes',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
  {
    id: 'alertSummary',
    label: 'Alertas',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
];

export interface BaseRow {
  plate: string;
  day: string;
  customer: string;
  distributor: string;
  alertType: string;
  severity: string;
  distance: number;
  max: number;
  avg: number;
  idle: string;
  trips: number;
  alerts: number;
}

export const BASE_ROWS: BaseRow[] = [
  { plate: 'ABC-1234', day: '2026-08-03', customer: 'Cliente A1', distributor: 'Dist. 01', alertType: 'Exceso de velocidad', severity: 'Alta', distance: 412.4, max: 118, avg: 62, idle: '1h 12m', trips: 9, alerts: 4 },
  { plate: 'DEF-5678', day: '2026-08-03', customer: 'Cliente A1', distributor: 'Dist. 01', alertType: 'Frenada brusca', severity: 'Media', distance: 338.1, max: 96, avg: 55, idle: '2h 04m', trips: 7, alerts: 2 },
  { plate: 'GHI-9012', day: '2026-08-04', customer: 'Cliente A1', distributor: 'Dist. 01', alertType: 'Exceso de velocidad', severity: 'Alta', distance: 276.9, max: 131, avg: 71, idle: '0h 48m', trips: 6, alerts: 6 },
  { plate: 'JKL-3456', day: '2026-08-04', customer: 'Cliente A1', distributor: 'Dist. 02', alertType: 'Ralentí prolongado', severity: 'Baja', distance: 210.5, max: 88, avg: 49, idle: '3h 27m', trips: 5, alerts: 1 },
  { plate: 'MNO-7890', day: '2026-08-05', customer: 'Cliente A1', distributor: 'Dist. 02', alertType: 'Salida de zona', severity: 'Media', distance: 156.4, max: 104, avg: 58, idle: '1h 33m', trips: 4, alerts: 3 },
  { plate: 'PQR-2345', day: '2026-08-05', customer: 'Cliente A1', distributor: 'Dist. 02', alertType: 'Frenada brusca', severity: 'Media', distance: 132.8, max: 79, avg: 44, idle: '0h 51m', trips: 3, alerts: 2 },
  { plate: 'STU-6789', day: '2026-08-06', customer: 'Cliente A1', distributor: 'Dist. 01', alertType: 'Exceso de velocidad', severity: 'Alta', distance: 98.2, max: 126, avg: 67, idle: '0h 22m', trips: 2, alerts: 5 },
  { plate: 'VWX-0123', day: '2026-08-06', customer: 'Cliente A1', distributor: 'Dist. 01', alertType: 'Ralentí prolongado', severity: 'Baja', distance: 74.6, max: 71, avg: 41, idle: '4h 08m', trips: 2, alerts: 1 },
];

export interface TypedError {
  code: string;
  httpStatus: string;
  title: string;
  body: string;
  trace: string;
}

export const ERROR_FIXTURES: Record<'timeout' | 'provider-unavailable' | 'forbidden', TypedError> = {
  timeout: {
    code: 'QUERY_TIMEOUT',
    httpStatus: '504',
    title: 'La consulta superó el tiempo máximo de ejecución',
    body: 'Trino canceló la consulta a los 60 s. Reduce el rango de fechas o el número de unidades, o ejecútala en segundo plano.',
    trace: 'trace_id      8c31-77ba\ntrino_query   20260822_141233_00042\nrows_scanned  1.284.902.117\nstatus        CANCELLED',
  },
  'provider-unavailable': {
    code: 'PROVIDER_UNAVAILABLE',
    httpStatus: '503',
    title: 'La capa semántica no está disponible',
    body: 'CubeSemanticProvider no responde. Los reportes guardados no se han perdido: la definición es canónica y no depende del proveedor.',
    trace: 'trace_id      2fa9-04d1\nprovider      CubeSemanticProvider\nupstream      connect ECONNREFUSED\nstatus        UNAVAILABLE',
  },
  forbidden: {
    code: 'DATASET_FORBIDDEN',
    httpStatus: '403',
    title: 'No tienes acceso a este dataset',
    body: 'Tu SecurityContext no incluye permiso sobre silver_location_events. La consulta se rechazó antes de llegar a Trino.',
    trace: 'trace_id      b704-1e59\ntenant_id     TENANT-A\ndataset       silver_location_events\npolicy        deny (scope)\nstatus        FORBIDDEN',
  },
};

export interface ReportSummary {
  id: string;
  name: string;
  dataset: string;
  updatedLabel: string;
  author: string;
  version: string;
  scope: 'mine' | 'shared';
}

export const REPORT_FIXTURES: ReportSummary[] = [
  { id: 'r1', name: 'Actividad diaria por vehículo', dataset: 'vehicleActivity', updatedLabel: 'hace 2 h', author: 'Yo', version: 'v3', scope: 'mine' },
  { id: 'r2', name: 'Alertas por tipo y severidad', dataset: 'alertSummary', updatedLabel: 'ayer', author: 'Yo', version: 'v1', scope: 'mine' },
  { id: 'r3', name: 'Resumen de viajes · agosto', dataset: 'tripSummary', updatedLabel: 'hace 3 días', author: 'Yo', version: 'v2', scope: 'mine' },
  { id: 'r4', name: 'Tiempo detenido por cliente', dataset: 'vehicleActivity', updatedLabel: 'hace 1 semana', author: 'Yo', version: 'v1', scope: 'mine' },
  { id: 'r5', name: 'Conducción · flota completa', dataset: 'vehicleActivity', updatedLabel: 'hace 5 h', author: 'M. Rojas', version: 'v4', scope: 'shared' },
  { id: 'r6', name: 'Excesos de velocidad', dataset: 'alertSummary', updatedLabel: 'hace 2 días', author: 'J. Peña', version: 'v2', scope: 'shared' },
  { id: 'r7', name: 'Kilometraje por distribuidor', dataset: 'vehicleActivity', updatedLabel: 'hace 4 días', author: 'L. Cárdenas', version: 'v1', scope: 'shared' },
];

export const HYPOTHESIS_FIXTURES = [
  { id: 'H1', label: 'Semantic Modeling', state: 'PASS' },
  { id: 'H2', label: 'Query Abstraction', state: 'PASS' },
  { id: 'H3', label: 'Trino', state: 'PASS' },
  { id: 'H4', label: 'Multitenancy', state: 'PASS' },
  { id: 'H5', label: 'Performance', state: 'PARCIAL' },
  { id: 'H6', label: 'Scale', state: 'EN CURSO' },
  { id: 'H7', label: 'Maintainability', state: 'PASS' },
  { id: 'H8', label: 'OSS', state: 'PARCIAL' },
] as const;

export const SCENARIO_FIXTURES = [
  { id: 'P1 · Simple aggregate', coldSeconds: 0.9, warmSeconds: 0.3 },
  { id: 'P2 · Typical interactive', coldSeconds: 4.1, warmSeconds: 1.2 },
  { id: 'P3 · Large historical', coldSeconds: 38.0, warmSeconds: 9.4 },
  { id: 'P4 · Complex joins', coldSeconds: 11.8, warmSeconds: 3.6 },
  { id: 'P5 · High cardinality', coldSeconds: 24.5, warmSeconds: 14.1 },
] as const;

export const ADMIN_DIMENSION_FIXTURES = [
  { name: 'Matrícula', mapping: 'unit_daily_activity.plate', state: 'activo' as const },
  { name: 'Día', mapping: 'unit_daily_activity.date', state: 'activo' as const },
  { name: 'Cliente', mapping: 'unit_daily_activity.customer_id', state: 'activo' as const },
  { name: 'Distribuidor', mapping: 'unit_daily_activity.distributor_id', state: 'activo' as const },
  { name: 'Tipo de alerta', mapping: 'alert_summary.alert_type', state: 'borrador' as const },
];

export const ADMIN_METRIC_FIXTURES = [
  { name: 'Distancia total', mapping: 'SUM(distance_km)', state: 'activo' as const },
  { name: 'Velocidad máxima', mapping: 'MAX(max_speed)', state: 'activo' as const },
  { name: 'Velocidad media', mapping: 'AVG(avg_speed)', state: 'activo' as const },
  { name: 'Tiempo detenido', mapping: 'SUM(idle_seconds)', state: 'borrador' as const },
  { name: 'Alertas', mapping: 'SUM(alert_count)', state: 'activo' as const },
];
```

Create `web-portal/libs/web/mock-data/src/lib/semantic-catalog.service.ts`:

```typescript
import { Injectable } from '@angular/core';
import { CatalogDataset, DATASET_FIXTURES } from './fixtures';

@Injectable({ providedIn: 'root' })
export class SemanticCatalogService {
  listDatasets(): Promise<CatalogDataset[]> {
    return Promise.resolve(DATASET_FIXTURES);
  }
}
```

Create `web-portal/libs/web/mock-data/src/lib/reports.service.ts`:

```typescript
import { Injectable } from '@angular/core';
import { REPORT_FIXTURES, ReportSummary } from './fixtures';

@Injectable({ providedIn: 'root' })
export class ReportsService {
  list(scope: 'mine' | 'shared'): Promise<ReportSummary[]> {
    return Promise.resolve(REPORT_FIXTURES.filter((r) => r.scope === scope));
  }
}
```

Create `web-portal/libs/web/mock-data/src/lib/semantic-query.service.ts`:

```typescript
import { Injectable } from '@angular/core';
import { SemanticQuery, SemanticResult } from '@web-portal/shared/semantic-types';
import { BASE_ROWS, BaseRow } from './fixtures';

export interface SemanticQueryExecution {
  result: SemanticResult;
  latencyLabel: string;
  cache: 'hit' | 'miss';
}

const FIELD_ACCESSORS: Record<string, (row: BaseRow) => string | number> = {
  'vehicle.plate': (r) => r.plate,
  'calendar.day': (r) => r.day,
  'customer.name': (r) => r.customer,
  'distributor.name': (r) => r.distributor,
  'alert.type': (r) => r.alertType,
  'alert.severity': (r) => r.severity,
  'distance.total': (r) => `${r.distance.toFixed(1)} km`,
  'speed.maximum': (r) => `${r.max} km/h`,
  'speed.average': (r) => `${r.avg} km/h`,
  'idle.totalTime': (r) => r.idle,
  'trip.count': (r) => r.trips,
  'alert.count': (r) => r.alerts,
};

@Injectable({ providedIn: 'root' })
export class SemanticQueryService {
  execute(query: SemanticQuery, options: { cacheHit?: boolean } = {}): Promise<SemanticQueryExecution> {
    const cache: 'hit' | 'miss' = options.cacheHit ? 'hit' : 'miss';
    const delayMs = cache === 'hit' ? 350 : 1300;

    const columns = [...query.dimensions.map((d) => d.id), ...query.metrics.map((m) => m.id)];
    const rows = BASE_ROWS.map((row) => {
      const record: Record<string, unknown> = {};
      for (const column of columns) {
        record[column] = FIELD_ACCESSORS[column]?.(row) ?? null;
      }
      return record;
    });

    const execution: SemanticQueryExecution = {
      result: { columns, rows },
      cache,
      latencyLabel: cache === 'hit' ? '0,31 s' : '1,42 s',
    };

    return new Promise((resolve) => setTimeout(() => resolve(execution), delayMs));
  }
}
```

Update `web-portal/libs/web/mock-data/src/index.ts`:

```typescript
export * from './lib/fixtures';
export * from './lib/semantic-catalog.service';
export * from './lib/reports.service';
export * from './lib/semantic-query.service';
```

- [ ] **Step 5: Run the tests to verify they pass**

```bash
pnpm nx test mock-data
```

Expected: PASS (adjust the `execute` test's cache-hit assertion timing is not an issue — `setTimeout` resolves the promise, Jest awaits it normally with real timers).

- [ ] **Step 6: Commit**

```bash
git add libs/web/mock-data
git commit -m "feat(mock-data): port mockup fixtures behind injectable data-source services"
```

---

## Task 6: `libs/web/ui` — Chip and Badge components

**Files:**
- Create: `web-portal/libs/web/ui/src/lib/chip/chip.component.ts`
- Create: `web-portal/libs/web/ui/src/lib/chip/chip.component.spec.ts`
- Create: `web-portal/libs/web/ui/src/lib/badge/badge.component.ts`
- Create: `web-portal/libs/web/ui/src/lib/badge/badge.component.spec.ts`
- Create: `web-portal/libs/web/ui/src/index.ts`

**Interfaces:**
- Produces (import path `@web-portal/ui`): `ChipComponent` (standalone, selector `web-chip`), inputs `label: string`, `active: boolean`, `variant: 'toggle' | 'dataset' | 'display'`; output `activate: EventEmitter<void>`. `BadgeComponent` (standalone, selector `web-badge`), input `state: string` (renders text; caller maps state to `tone` via `tone: 'positive' | 'warning' | 'negative'`).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library ui \
  --directory=libs/web/ui \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/ui \
  --no-interactive
```

- [ ] **Step 2: Write the failing tests**

Create `web-portal/libs/web/ui/src/lib/chip/chip.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ChipComponent } from './chip.component';

describe('ChipComponent', () => {
  let fixture: ComponentFixture<ChipComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [ChipComponent] }).compileComponents();
    fixture = TestBed.createComponent(ChipComponent);
    fixture.componentRef.setInput('label', 'Matrícula');
    fixture.componentRef.setInput('active', false);
    fixture.componentRef.setInput('variant', 'toggle');
    fixture.detectChanges();
  });

  it('renders the label', () => {
    const text = fixture.nativeElement.textContent;
    expect(text).toContain('Matrícula');
  });

  it('emits activate on click', () => {
    const spy = jest.fn();
    fixture.componentInstance.activate.subscribe(spy);
    fixture.nativeElement.querySelector('button').click();
    expect(spy).toHaveBeenCalled();
  });
});
```

Create `web-portal/libs/web/ui/src/lib/badge/badge.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { BadgeComponent } from './badge.component';

describe('BadgeComponent', () => {
  let fixture: ComponentFixture<BadgeComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [BadgeComponent] }).compileComponents();
    fixture = TestBed.createComponent(BadgeComponent);
    fixture.componentRef.setInput('state', 'PASS');
    fixture.componentRef.setInput('tone', 'positive');
    fixture.detectChanges();
  });

  it('renders the state text', () => {
    expect(fixture.nativeElement.textContent).toContain('PASS');
  });
});
```

- [ ] **Step 3: Run the tests to verify they fail**

```bash
pnpm nx test ui
```

Expected: FAIL — cannot find the component modules.

- [ ] **Step 4: Implement the components**

Create `web-portal/libs/web/ui/src/lib/chip/chip.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, EventEmitter, Input, Output } from '@angular/core';

@Component({
  selector: 'web-chip',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <button type="button" class="chip" [class.active]="active" [class]="variant" (click)="activate.emit()">
      {{ label }}
    </button>
  `,
  styles: [`
    .chip {
      font-family: var(--font-sans);
      font-size: 12.5px;
      padding: 7px 11px;
      cursor: pointer;
      border: 1px solid var(--color-border);
      background: var(--color-surface);
      color: var(--color-text-primary);
    }
    .chip.active {
      border-color: var(--color-accent);
      background: var(--color-accent);
      color: var(--color-surface);
    }
  `],
})
export class ChipComponent {
  @Input({ required: true }) label = '';
  @Input() active = false;
  @Input() variant: 'toggle' | 'dataset' | 'display' = 'toggle';
  @Output() activate = new EventEmitter<void>();
}
```

Create `web-portal/libs/web/ui/src/lib/badge/badge.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, Input } from '@angular/core';

@Component({
  selector: 'web-badge',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<span class="badge" [class]="tone">{{ state }}</span>`,
  styles: [`
    .badge {
      font-family: var(--font-mono);
      font-size: 11px;
      letter-spacing: 0.06em;
      border: 1px solid currentColor;
      padding: 4px 8px;
      text-align: center;
      display: inline-block;
    }
    .badge.positive { color: var(--color-success); }
    .badge.warning { color: var(--color-warning); }
    .badge.negative { color: var(--color-accent); }
  `],
})
export class BadgeComponent {
  @Input({ required: true }) state = '';
  @Input() tone: 'positive' | 'warning' | 'negative' = 'positive';
}
```

Update `web-portal/libs/web/ui/src/index.ts`:

```typescript
export * from './lib/chip/chip.component';
export * from './lib/badge/badge.component';
```

- [ ] **Step 5: Run the tests to verify they pass**

```bash
pnpm nx test ui
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add libs/web/ui
git commit -m "feat(ui): add Chip and Badge shared components"
```

---

## Task 7: App shell — routing and top navigation

**Files:**
- Modify: `web-portal/apps/web/src/app/app.routes.ts`
- Modify: `web-portal/apps/web/src/app/app.component.ts`
- Modify: `web-portal/apps/web/src/app/app.component.html` (or inline template if the generator produced one)
- Test: `web-portal/apps/web/src/app/app.component.spec.ts`

**Interfaces:**
- Produces: routes `''` (catalog), `'designer'`, `'admin'`, `'evidence'` registered in `app.routes.ts`. Later feature tasks provide the components these routes point to via `loadComponent`.
- Consumes: none from earlier tasks (styles come from Task 4's global `styles.scss`).

- [ ] **Step 1: Write the failing test**

Modify `web-portal/apps/web/src/app/app.component.spec.ts` to replace its content with:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AppComponent } from './app.component';
import { routes } from './app.routes';

describe('AppComponent', () => {
  let fixture: ComponentFixture<AppComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [AppComponent],
      providers: [provideRouter(routes)],
    }).compileComponents();
    fixture = TestBed.createComponent(AppComponent);
    fixture.detectChanges();
  });

  it('renders the four navigation tabs', () => {
    const text = fixture.nativeElement.textContent;
    expect(text).toContain('Reportes');
    expect(text).toContain('Designer');
    expect(text).toContain('Modelo semántico');
    expect(text).toContain('Evidencia PoC');
  });
});
```

- [ ] **Step 2: Run it to verify it fails**

```bash
pnpm nx test web
```

Expected: FAIL — the default Nx welcome template doesn't contain that text.

- [ ] **Step 3: Define the routes**

Replace `web-portal/apps/web/src/app/app.routes.ts` with (the four route components are placeholders here that Tasks 8/9/14/15 will replace with real `loadComponent` targets — until then, point every route at a trivial inline standalone component so the app compiles):

```typescript
import { Route } from '@angular/router';
import { Component } from '@angular/core';

@Component({ selector: 'web-placeholder', standalone: true, template: `<p>Pendiente</p>` })
class PlaceholderComponent {}

export const routes: Route[] = [
  { path: '', component: PlaceholderComponent, title: 'Catálogo · CL2 Reporting' },
  { path: 'designer', component: PlaceholderComponent, title: 'Designer · CL2 Reporting' },
  { path: 'admin', component: PlaceholderComponent, title: 'Modelo semántico · CL2 Reporting' },
  { path: 'evidence', component: PlaceholderComponent, title: 'Evidencia PoC · CL2 Reporting' },
];
```

- [ ] **Step 4: Implement the shell**

Replace `web-portal/apps/web/src/app/app.component.ts` with:

```typescript
import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';

@Component({
  selector: 'web-root',
  standalone: true,
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="shell">
      <header class="topbar">
        <div class="brand">
          <p class="wordmark">CL2 REPORTING</p>
          <nav class="tabs">
            <a routerLink="/" routerLinkActive="active" [routerLinkActiveOptions]="{ exact: true }">Reportes</a>
            <a routerLink="/designer" routerLinkActive="active">Designer</a>
            <a routerLink="/admin" routerLinkActive="active">Modelo semántico</a>
            <a routerLink="/evidence" routerLinkActive="active">Evidencia PoC</a>
          </nav>
        </div>
        <div class="security-context">
          <span class="tenant">TENANT-A</span>
          <span class="claim">CUSTOMER-A1</span>
          <span class="claim">REPORT_VIEWER</span>
        </div>
      </header>
      <main>
        <router-outlet />
      </main>
    </div>
  `,
  styles: [`
    .shell { min-height: 100vh; display: flex; flex-direction: column; }
    .topbar {
      display: flex; align-items: center; justify-content: space-between; gap: 32px;
      padding: 0 28px; height: 60px; background: var(--color-dark-surface); color: var(--color-surface);
    }
    .brand { display: flex; align-items: center; gap: 28px; }
    .wordmark { font-family: var(--font-mono); font-size: 13px; letter-spacing: 0.16em; margin: 0; }
    .tabs { display: flex; gap: 4px; }
    .tabs a {
      font-family: var(--font-sans); font-size: 14px; font-weight: 500;
      padding: 8px 14px; color: var(--color-dark-text-muted); text-decoration: none; cursor: pointer;
    }
    .tabs a.active { background: var(--color-surface); color: var(--color-text-primary); }
    .security-context { display: flex; gap: 6px; align-items: center; }
    .security-context .tenant {
      font-family: var(--font-mono); font-size: 12px; background: var(--color-accent);
      color: var(--color-surface); padding: 5px 9px;
    }
    .security-context .claim {
      font-family: var(--font-mono); font-size: 12px; border: 1px solid var(--color-dark-border);
      color: var(--color-dark-text-accent); padding: 4px 9px;
    }
    main { flex: 1; }
  `],
})
export class AppComponent {}
```

Note: the SecurityContext values (`TENANT-A`, `CUSTOMER-A1`, `REPORT_VIEWER`) are hardcoded here — real OIDC-derived values are out of scope per this plan's Global Constraints and land in a future backend-wiring plan.

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test web
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add apps/web/src/app
git commit -m "feat(web): add app shell with routing and top navigation"
```

---

## Task 8: `feature-catalog`

**Files:**
- Create: `web-portal/libs/web/feature-catalog/src/lib/catalog.component.ts`
- Create: `web-portal/libs/web/feature-catalog/src/lib/catalog.component.spec.ts`
- Create: `web-portal/libs/web/feature-catalog/src/index.ts`
- Modify: `web-portal/apps/web/src/app/app.routes.ts` (route `''`)

**Interfaces:**
- Consumes: `ReportsService.list(scope)` from `@web-portal/mock-data` (Task 5).
- Produces (import path `@web-portal/feature-catalog`): `CatalogComponent` (standalone, selector `web-catalog`).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library feature-catalog \
  --directory=libs/web/feature-catalog \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/feature-catalog \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/feature-catalog/src/lib/catalog.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { CatalogComponent } from './catalog.component';

describe('CatalogComponent', () => {
  let fixture: ComponentFixture<CatalogComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [CatalogComponent] }).compileComponents();
    fixture = TestBed.createComponent(CatalogComponent);
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
  });

  it('shows "Mis reportes" tab active by default, listing 4 reports', () => {
    const rows = fixture.nativeElement.querySelectorAll('[data-testid="report-row"]');
    expect(rows.length).toBe(4);
  });

  it('switches to shared reports on tab click, listing 3 reports', async () => {
    const sharedTab: HTMLButtonElement = fixture.nativeElement.querySelector('[data-testid="tab-shared"]');
    sharedTab.click();
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();

    const rows = fixture.nativeElement.querySelectorAll('[data-testid="report-row"]');
    expect(rows.length).toBe(3);
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test feature-catalog
```

Expected: FAIL — cannot find `./catalog.component`.

- [ ] **Step 4: Implement the component**

Create `web-portal/libs/web/feature-catalog/src/lib/catalog.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { Router } from '@angular/router';
import { ReportsService, ReportSummary } from '@web-portal/mock-data';

@Component({
  selector: 'web-catalog',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="catalog">
      <div class="head">
        <div>
          <p class="eyebrow">CATÁLOGO</p>
          <h1>Reportes</h1>
        </div>
        <button type="button" class="primary" (click)="goToDesigner()">Nuevo reporte</button>
      </div>
      <div class="tabs">
        <button type="button" data-testid="tab-mine" [class.active]="scope() === 'mine'" (click)="setScope('mine')">
          Mis reportes
        </button>
        <button type="button" data-testid="tab-shared" [class.active]="scope() === 'shared'" (click)="setScope('shared')">
          Compartidos conmigo
        </button>
      </div>
      <div class="table">
        <div class="header-row">
          <span>NOMBRE</span><span>DATASET</span><span>ACTUALIZADO</span><span>AUTOR</span><span>VERSIÓN</span>
        </div>
        @for (report of reports(); track report.id) {
          <div class="row" data-testid="report-row" (click)="goToDesigner()">
            <span>{{ report.name }}</span>
            <span>{{ report.dataset }}</span>
            <span>{{ report.updatedLabel }}</span>
            <span>{{ report.author }}</span>
            <span>{{ report.version }}</span>
          </div>
        }
      </div>
    </main>
  `,
  styles: [`
    .catalog { padding: 40px 48px 64px; max-width: 1400px; margin: 0 auto; }
    .head { display: flex; align-items: flex-end; justify-content: space-between; margin-bottom: 32px; }
    .eyebrow { font-family: var(--font-mono); font-size: 12px; letter-spacing: 0.14em; color: var(--color-accent); }
    h1 { font-size: 34px; font-weight: 600; margin: 0; }
    .primary {
      font-family: var(--font-sans); font-size: 14px; font-weight: 500;
      background: var(--color-accent); color: var(--color-surface); border: none; padding: 12px 20px; cursor: pointer;
    }
    .tabs button {
      font-family: var(--font-sans); font-size: 13px; font-weight: 500; padding: 11px 18px; cursor: pointer;
      background: var(--color-border-muted); color: var(--color-text-secondary); border: 1px solid var(--color-border);
    }
    .tabs button.active { background: var(--color-surface); color: var(--color-text-primary); }
    .table { background: var(--color-surface); border: 1px solid var(--color-border); }
    .header-row, .row {
      display: grid; grid-template-columns: 2.2fr 1.3fr 1fr 0.9fr 0.7fr; gap: 24px; padding: 14px 24px;
      border-bottom: 1px solid var(--color-border-muted);
    }
    .header-row { font-family: var(--font-mono); font-size: 11px; letter-spacing: 0.12em; color: var(--color-text-secondary); background: var(--color-surface-muted); }
    .row { cursor: pointer; }
  `],
})
export class CatalogComponent {
  private readonly reportsService = inject(ReportsService);
  private readonly router = inject(Router);

  readonly scope = signal<'mine' | 'shared'>('mine');
  readonly reports = signal<ReportSummary[]>([]);

  constructor() {
    this.load();
  }

  setScope(scope: 'mine' | 'shared'): void {
    this.scope.set(scope);
    this.load();
  }

  goToDesigner(): void {
    this.router.navigateByUrl('/designer');
  }

  private load(): void {
    this.reportsService.list(this.scope()).then((reports) => this.reports.set(reports));
  }
}
```

Update `web-portal/libs/web/feature-catalog/src/index.ts`:

```typescript
export * from './lib/catalog.component';
```

- [ ] **Step 5: Wire the route**

Modify `web-portal/apps/web/src/app/app.routes.ts`: replace the `path: ''` entry to lazy-load the real component instead of `PlaceholderComponent`:

```typescript
{
  path: '',
  loadComponent: () => import('@web-portal/feature-catalog').then((m) => m.CatalogComponent),
  title: 'Catálogo · CL2 Reporting',
},
```

- [ ] **Step 6: Run the test to verify it passes**

```bash
pnpm nx test feature-catalog
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add libs/web/feature-catalog apps/web/src/app/app.routes.ts
git commit -m "feat(feature-catalog): port Catálogo screen against mock reports"
```

---

## Task 9: `feature-designer` (part 1) — state service and query model

**Files:**
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-state.service.ts`
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-state.service.spec.ts`
- Create: `web-portal/libs/web/feature-designer/src/index.ts`

**Interfaces:**
- Consumes: `SemanticCatalogService`, `SemanticQueryService`, `ERROR_FIXTURES`, `CatalogDataset` from `@web-portal/mock-data` (Task 5); `SemanticQuery`, `SemanticDimension`, `SemanticMetric` from `@web-portal/shared/semantic-types` (Task 3).
- Produces (import path `@web-portal/feature-designer`, used by Tasks 10-13):
  ```typescript
  export type DesignerRunState =
    | { status: 'idle' }
    | { status: 'running'; cache: 'hit' | 'miss' }
    | { status: 'async'; estimateLabel: string }
    | { status: 'error'; error: TypedError }
    | { status: 'done'; result: SemanticResult; cache: 'hit' | 'miss'; latencyLabel: string };
  ```
  `DesignerStateService` (Angular `@Injectable({ providedIn: 'root' })`) exposing:
  - `readonly query: Signal<SemanticQuery>`
  - `readonly run: Signal<DesignerRunState>`
  - `readonly view: Signal<'table' | 'chart'>`
  - `readonly datasets: Signal<CatalogDataset[]>`
  - `setDataset(id: string): void`
  - `toggleDimension(id: string): void`
  - `toggleMetric(id: string): void`
  - `setView(view: 'table' | 'chart'): void`
  - `execute(): void`
  - `reset(): void`
  - `simulateAsync(): void`
  - `simulateError(kind: 'timeout' | 'provider-unavailable' | 'forbidden'): void`

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library feature-designer \
  --directory=libs/web/feature-designer \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/feature-designer \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/feature-designer/src/lib/designer-state.service.spec.ts`:

```typescript
import { TestBed } from '@angular/core/testing';
import { DesignerStateService } from './designer-state.service';

describe('DesignerStateService', () => {
  let service: DesignerStateService;

  beforeEach(() => {
    TestBed.configureTestingModule({});
    service = TestBed.inject(DesignerStateService);
  });

  it('starts idle with the vehicleActivity dataset preselected', () => {
    expect(service.run()).toEqual({ status: 'idle' });
    expect(service.query().dataset).toBe('vehicleActivity');
  });

  it('toggling a dimension adds and removes it from the query and resets run to idle', () => {
    service.toggleDimension('vehicle.plate');
    expect(service.query().dimensions.map((d) => d.id)).toContain('vehicle.plate');

    service.toggleDimension('vehicle.plate');
    expect(service.query().dimensions.map((d) => d.id)).not.toContain('vehicle.plate');
  });

  it('execute() transitions idle -> running -> done', async () => {
    service.toggleDimension('vehicle.plate');
    service.toggleMetric('distance.total');

    service.execute();
    expect(service.run().status).toBe('running');

    await new Promise((resolve) => setTimeout(resolve, 1400));
    expect(service.run().status).toBe('done');
  });

  it('simulateAsync() transitions directly to async', () => {
    service.simulateAsync();
    expect(service.run()).toEqual({ status: 'async', estimateLabel: expect.any(String) });
  });

  it('simulateError() transitions directly to error with the matching typed error', () => {
    service.simulateError('timeout');
    const run = service.run();
    expect(run.status).toBe('error');
    if (run.status === 'error') {
      expect(run.error.code).toBe('QUERY_TIMEOUT');
    }
  });

  it('reset() returns to idle', () => {
    service.simulateError('forbidden');
    service.reset();
    expect(service.run()).toEqual({ status: 'idle' });
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test feature-designer
```

Expected: FAIL — cannot find `./designer-state.service`.

- [ ] **Step 4: Implement the service**

Create `web-portal/libs/web/feature-designer/src/lib/designer-state.service.ts`:

```typescript
import { Injectable, computed, inject, signal } from '@angular/core';
import { SemanticQuery, SemanticResult } from '@web-portal/shared/semantic-types';
import {
  CatalogDataset,
  ERROR_FIXTURES,
  SemanticCatalogService,
  SemanticQueryService,
  TypedError,
} from '@web-portal/mock-data';

export type DesignerRunState =
  | { status: 'idle' }
  | { status: 'running'; cache: 'hit' | 'miss' }
  | { status: 'async'; estimateLabel: string }
  | { status: 'error'; error: TypedError }
  | { status: 'done'; result: SemanticResult; cache: 'hit' | 'miss'; latencyLabel: string };

const INITIAL_QUERY: SemanticQuery = {
  dataset: 'vehicleActivity',
  dimensions: [],
  metrics: [],
  filters: [],
  sorts: [],
};

@Injectable({ providedIn: 'root' })
export class DesignerStateService {
  private readonly catalog = inject(SemanticCatalogService);
  private readonly queryService = inject(SemanticQueryService);

  private readonly _query = signal<SemanticQuery>(INITIAL_QUERY);
  private readonly _run = signal<DesignerRunState>({ status: 'idle' });
  private readonly _view = signal<'table' | 'chart'>('table');
  private readonly _datasets = signal<CatalogDataset[]>([]);

  readonly query = this._query.asReadonly();
  readonly run = this._run.asReadonly();
  readonly view = this._view.asReadonly();
  readonly datasets = this._datasets.asReadonly();

  readonly currentDataset = computed(() =>
    this._datasets().find((d) => d.id === this._query().dataset)
  );

  constructor() {
    this.catalog.listDatasets().then((datasets) => this._datasets.set(datasets));
  }

  setDataset(id: string): void {
    this._query.update((q) => ({ ...q, dataset: id, dimensions: [], metrics: [] }));
    this._run.set({ status: 'idle' });
  }

  toggleDimension(id: string): void {
    this._query.update((q) => ({
      ...q,
      dimensions: q.dimensions.some((d) => d.id === id)
        ? q.dimensions.filter((d) => d.id !== id)
        : [...q.dimensions, { id }],
    }));
    this._run.set({ status: 'idle' });
  }

  toggleMetric(id: string): void {
    this._query.update((q) => ({
      ...q,
      metrics: q.metrics.some((m) => m.id === id)
        ? q.metrics.filter((m) => m.id !== id)
        : [...q.metrics, { id }],
    }));
    this._run.set({ status: 'idle' });
  }

  setView(view: 'table' | 'chart'): void {
    this._view.set(view);
  }

  execute(cacheHit = false): void {
    this._run.set({ status: 'running', cache: cacheHit ? 'hit' : 'miss' });
    this.queryService.execute(this._query(), { cacheHit }).then(({ result, cache, latencyLabel }) => {
      this._run.set({ status: 'done', result, cache, latencyLabel });
    });
  }

  reset(): void {
    this._run.set({ status: 'idle' });
  }

  simulateAsync(): void {
    this._run.set({
      status: 'async',
      estimateLabel: 'Estimado 38 s para 500 unidades sobre 12 meses.',
    });
  }

  simulateError(kind: 'timeout' | 'provider-unavailable' | 'forbidden'): void {
    this._run.set({ status: 'error', error: ERROR_FIXTURES[kind] });
  }
}
```

Update `web-portal/libs/web/feature-designer/src/index.ts`:

```typescript
export * from './lib/designer-state.service';
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test feature-designer
```

Expected: PASS. (The `execute()` test waits 1400ms for the real `setTimeout` in `SemanticQueryService` — this is intentional to keep the mock timing identical to the mockup; do not fake timers here since the state service also relies on real async scheduling.)

- [ ] **Step 6: Commit**

```bash
git add libs/web/feature-designer
git commit -m "feat(feature-designer): add Designer state machine and query model"
```

---

## Task 10: `feature-designer` (part 2) — picker UI and live query chips

**Files:**
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-picker.component.ts`
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-picker.component.spec.ts`
- Modify: `web-portal/libs/web/feature-designer/src/index.ts`

**Interfaces:**
- Consumes: `DesignerStateService` (Task 9), `ChipComponent` from `@web-portal/ui` (Task 6).
- Produces: `DesignerPickerComponent` (standalone, selector `web-designer-picker`) — renders dataset/dimension/metric chips and the live `CanonicalSemanticQuery` chip row. Exported for Task 12 to assemble into the full Designer page.

- [ ] **Step 1: Write the failing test**

Create `web-portal/libs/web/feature-designer/src/lib/designer-picker.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerPickerComponent } from './designer-picker.component';
import { DesignerStateService } from './designer-state.service';

describe('DesignerPickerComponent', () => {
  let fixture: ComponentFixture<DesignerPickerComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [DesignerPickerComponent] }).compileComponents();
    fixture = TestBed.createComponent(DesignerPickerComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
  });

  it('renders a chip for each dimension of the selected dataset', () => {
    const chips = fixture.nativeElement.querySelectorAll('[data-testid="dimension-chip"]');
    expect(chips.length).toBe(6);
  });

  it('clicking a dimension chip adds a query chip showing the dimension id', () => {
    const chip: HTMLElement = fixture.nativeElement.querySelector('[data-testid="dimension-chip"] button');
    chip.click();
    fixture.detectChanges();

    expect(state.query().dimensions[0].id).toBe('vehicle.plate');
    const queryChips = fixture.nativeElement.textContent;
    expect(queryChips).toContain('vehicle.plate');
  });
});
```

- [ ] **Step 2: Run it to verify it fails**

```bash
pnpm nx test feature-designer
```

Expected: FAIL — cannot find `./designer-picker.component`.

- [ ] **Step 3: Implement the component**

Create `web-portal/libs/web/feature-designer/src/lib/designer-picker.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { ChipComponent } from '@web-portal/ui';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-picker',
  standalone: true,
  imports: [ChipComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <aside class="picker">
      <p class="section-label">1 · DATASET</p>
      <div class="dataset-list">
        @for (dataset of state.datasets(); track dataset.id) {
          <button
            type="button"
            data-testid="dataset-option"
            class="dataset-option"
            [class.active]="dataset.id === state.query().dataset"
            (click)="state.setDataset(dataset.id)"
          >
            {{ dataset.label }}
          </button>
        }
      </div>

      <p class="section-label">2 · DIMENSIONS</p>
      <div class="chip-row">
        @for (dimension of state.currentDataset()?.dimensions ?? []; track dimension.id) {
          <span data-testid="dimension-chip">
            <web-chip
              [label]="dimension.label"
              [active]="isDimensionSelected(dimension.id)"
              (activate)="state.toggleDimension(dimension.id)"
            />
          </span>
        }
      </div>

      <p class="section-label">3 · METRICS</p>
      <div class="chip-row">
        @for (metric of state.currentDataset()?.metrics ?? []; track metric.id) {
          <span data-testid="metric-chip">
            <web-chip
              [label]="metric.label"
              [active]="isMetricSelected(metric.id)"
              (activate)="state.toggleMetric(metric.id)"
            />
          </span>
        }
      </div>

      <p class="section-label">CANONICAL SEMANTIC QUERY</p>
      <div class="chip-row query-chips">
        <span class="query-chip dataset">dataset: {{ state.query().dataset }}</span>
        @for (dimension of state.query().dimensions; track dimension.id) {
          <span class="query-chip dimension">{{ dimension.id }}</span>
        }
        @for (metric of state.query().metrics; track metric.id) {
          <span class="query-chip metric">{{ metric.id }}</span>
        }
      </div>
    </aside>
  `,
  styles: [`
    .picker { padding: 24px 22px; background: var(--color-surface); border-right: 1px solid var(--color-border); }
    .section-label { font-family: var(--font-mono); font-size: 11px; letter-spacing: 0.14em; color: var(--color-accent); margin: 18px 0 10px; }
    .dataset-list { display: flex; flex-direction: column; gap: 6px; }
    .dataset-option { text-align: left; cursor: pointer; padding: 11px 13px; background: var(--color-surface); border: 1px solid var(--color-border); }
    .dataset-option.active { border-color: var(--color-accent); }
    .chip-row { display: flex; flex-wrap: wrap; gap: 6px; }
    .query-chip { font-family: var(--font-mono); font-size: 11.5px; padding: 5px 9px; }
    .query-chip.dataset { background: var(--color-dark-surface); color: var(--color-surface); }
    .query-chip.dimension { border: 1px solid var(--color-input-border); color: var(--color-text-primary); }
    .query-chip.metric { border: 1px solid var(--color-accent); color: var(--color-accent); }
  `],
})
export class DesignerPickerComponent {
  readonly state = inject(DesignerStateService);

  isDimensionSelected(id: string): boolean {
    return this.state.query().dimensions.some((d) => d.id === id);
  }

  isMetricSelected(id: string): boolean {
    return this.state.query().metrics.some((m) => m.id === id);
  }
}
```

Update `web-portal/libs/web/feature-designer/src/index.ts` to add:

```typescript
export * from './lib/designer-picker.component';
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
pnpm nx test feature-designer
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add libs/web/feature-designer
git commit -m "feat(feature-designer): add dataset/dimension/metric picker with live query chips"
```

---

## Task 11: `feature-designer` (part 3) — execution states and result views

**Files:**
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-results.component.ts`
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-results.component.spec.ts`
- Modify: `web-portal/libs/web/feature-designer/src/index.ts`

**Interfaces:**
- Consumes: `DesignerStateService` (Task 9).
- Produces: `DesignerResultsComponent` (standalone, selector `web-designer-results`) — renders the idle/running/async/error/done panel and the table/chart toggle for the `done` state.

- [ ] **Step 1: Write the failing test**

Create `web-portal/libs/web/feature-designer/src/lib/designer-results.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerResultsComponent } from './designer-results.component';
import { DesignerStateService } from './designer-state.service';

describe('DesignerResultsComponent', () => {
  let fixture: ComponentFixture<DesignerResultsComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [DesignerResultsComponent] }).compileComponents();
    fixture = TestBed.createComponent(DesignerResultsComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
  });

  it('shows the idle placeholder by default', () => {
    expect(fixture.nativeElement.textContent).toContain('SIN RESULTADOS');
  });

  it('shows the running indicator while running', () => {
    state.toggleDimension('vehicle.plate');
    state.execute();
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Ejecutando consulta');
  });

  it('shows the async panel when simulated', () => {
    state.simulateAsync();
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('EJECUCIÓN ASÍNCRONA');
  });

  it('shows the typed error panel when simulated', () => {
    state.simulateError('forbidden');
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('DATASET_FORBIDDEN');
  });

  it('shows the table view once done', async () => {
    state.toggleDimension('vehicle.plate');
    state.toggleMetric('distance.total');
    state.execute(true);
    await new Promise((resolve) => setTimeout(resolve, 450));
    fixture.detectChanges();

    expect(fixture.nativeElement.querySelectorAll('[data-testid="result-row"]').length).toBe(8);
  });
});
```

- [ ] **Step 2: Run it to verify it fails**

```bash
pnpm nx test feature-designer
```

Expected: FAIL — cannot find `./designer-results.component`.

- [ ] **Step 3: Implement the component**

Create `web-portal/libs/web/feature-designer/src/lib/designer-results.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-results',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @switch (state.run().status) {
      @case ('idle') {
        <div class="panel idle">
          <p class="hint">SIN RESULTADOS</p>
          <p>Elige un dataset, al menos una dimensión y una métrica, y ejecuta la consulta.</p>
        </div>
      }
      @case ('running') {
        <div class="panel running">
          <p>Ejecutando consulta</p>
        </div>
      }
      @case ('async') {
        <div class="panel async">
          <p class="hint">EJECUCIÓN ASÍNCRONA</p>
          <h2>La consulta excede el umbral interactivo y se ha movido a segundo plano</h2>
          <p>{{ asyncEstimate() }}</p>
        </div>
      }
      @case ('error') {
        <div class="panel error">
          <span class="code">{{ errorInfo()?.code }}</span>
          <span class="http">HTTP {{ errorInfo()?.httpStatus }}</span>
          <h2>{{ errorInfo()?.title }}</h2>
          <p>{{ errorInfo()?.body }}</p>
          <pre>{{ errorInfo()?.trace }}</pre>
          <button type="button" (click)="state.reset()">Volver a la consulta</button>
        </div>
      }
      @case ('done') {
        <div class="panel done">
          <div class="view-tabs">
            <button type="button" [class.active]="state.view() === 'table'" (click)="state.setView('table')">Tabla</button>
            <button type="button" [class.active]="state.view() === 'chart'" (click)="state.setView('chart')">Gráfico</button>
          </div>
          @if (state.view() === 'table') {
            <div class="table">
              <div class="header-row">
                @for (column of doneResult()?.columns; track column) {
                  <span>{{ column }}</span>
                }
              </div>
              @for (row of doneResult()?.rows; track $index) {
                <div class="row" data-testid="result-row">
                  @for (column of doneResult()?.columns; track column) {
                    <span>{{ row[column] }}</span>
                  }
                </div>
              }
            </div>
          } @else {
            <div class="chart">
              @for (row of doneResult()?.rows; track $index) {
                <div class="bar-row" data-testid="result-bar">
                  <span>{{ row[doneResult()?.columns?.[0] ?? ''] }}</span>
                  <span>{{ row[doneResult()?.columns?.[1] ?? ''] }}</span>
                </div>
              }
            </div>
          }
        </div>
      }
    }
  `,
  styles: [`
    .panel { border: 1px solid var(--color-border); background: var(--color-surface); padding: 32px; min-height: 360px; }
    .hint { font-family: var(--font-mono); font-size: 13px; letter-spacing: 0.1em; color: var(--color-text-muted); }
    .panel.error { border-color: var(--color-accent); }
    .panel.error .code { font-family: var(--font-mono); font-size: 11px; background: var(--color-accent); color: var(--color-surface); padding: 5px 9px; margin-right: 8px; }
    pre { font-family: var(--font-mono); font-size: 12px; background: var(--color-surface-muted); border: 1px solid var(--color-border-muted); padding: 16px; }
    .view-tabs { display: flex; gap: 2px; margin-bottom: 16px; }
    .view-tabs button { font-family: var(--font-sans); font-size: 13px; padding: 9px 18px; border: 1px solid var(--color-border); background: var(--color-surface); cursor: pointer; }
    .view-tabs button.active { background: var(--color-dark-surface); color: var(--color-surface); border-color: var(--color-dark-surface); }
    .header-row, .row { display: grid; grid-template-columns: repeat(auto-fit, minmax(120px, 1fr)); gap: 20px; padding: 12px 0; border-bottom: 1px solid var(--color-border-muted); }
    .bar-row { display: flex; justify-content: space-between; padding: 8px 0; border-bottom: 1px solid var(--color-border-muted); }
  `],
})
export class DesignerResultsComponent {
  readonly state = inject(DesignerStateService);

  asyncEstimate() {
    const run = this.state.run();
    return run.status === 'async' ? run.estimateLabel : '';
  }

  errorInfo() {
    const run = this.state.run();
    return run.status === 'error' ? run.error : undefined;
  }

  doneResult() {
    const run = this.state.run();
    return run.status === 'done' ? run.result : undefined;
  }
}
```

Update `web-portal/libs/web/feature-designer/src/index.ts` to add:

```typescript
export * from './lib/designer-results.component';
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
pnpm nx test feature-designer
```

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add libs/web/feature-designer
git commit -m "feat(feature-designer): render idle/running/async/error/done result states"
```

---

## Task 12: `feature-designer` (part 4) — assemble the Designer page and wire the route

**Files:**
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-page.component.ts`
- Create: `web-portal/libs/web/feature-designer/src/lib/designer-page.component.spec.ts`
- Modify: `web-portal/libs/web/feature-designer/src/index.ts`
- Modify: `web-portal/apps/web/src/app/app.routes.ts` (route `'designer'`)

**Interfaces:**
- Consumes: `DesignerPickerComponent` (Task 10), `DesignerResultsComponent` (Task 11), `DesignerStateService` (Task 9).
- Produces (import path `@web-portal/feature-designer`): `DesignerPageComponent` (standalone, selector `web-designer-page`) — the routed entry point.

- [ ] **Step 1: Write the failing test**

Create `web-portal/libs/web/feature-designer/src/lib/designer-page.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerPageComponent } from './designer-page.component';

describe('DesignerPageComponent', () => {
  let fixture: ComponentFixture<DesignerPageComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [DesignerPageComponent] }).compileComponents();
    fixture = TestBed.createComponent(DesignerPageComponent);
    fixture.detectChanges();
  });

  it('renders both the picker and the results panel', () => {
    expect(fixture.nativeElement.querySelector('web-designer-picker')).toBeTruthy();
    expect(fixture.nativeElement.querySelector('web-designer-results')).toBeTruthy();
  });

  it('has a "Guardar" and an "Ejecutar" action', () => {
    expect(fixture.nativeElement.textContent).toContain('Guardar');
    expect(fixture.nativeElement.textContent).toContain('Ejecutar');
  });
});
```

- [ ] **Step 2: Run it to verify it fails**

```bash
pnpm nx test feature-designer
```

Expected: FAIL — cannot find `./designer-page.component`.

- [ ] **Step 3: Implement the page**

Create `web-portal/libs/web/feature-designer/src/lib/designer-page.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { DesignerPickerComponent } from './designer-picker.component';
import { DesignerResultsComponent } from './designer-results.component';
import { DesignerStateService } from './designer-state.service';

@Component({
  selector: 'web-designer-page',
  standalone: true,
  imports: [DesignerPickerComponent, DesignerResultsComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="designer">
      <web-designer-picker />
      <section class="workspace">
        <div class="toolbar">
          <button type="button" (click)="saveOpen.set(true)">Guardar</button>
          <button type="button" class="primary" (click)="state.execute()">Ejecutar</button>
        </div>
        <div class="results">
          <web-designer-results />
        </div>
      </section>
    </div>

    @if (saveOpen()) {
      <div class="modal-backdrop" (click)="saveOpen.set(false)">
        <div class="modal" (click)="$event.stopPropagation()">
          <h2>Guardar reporte</h2>
          <label>
            Nombre
            <input type="text" [value]="saveName()" (input)="onNameInput($event)" />
          </label>
          <label class="share">
            <input type="checkbox" [checked]="shareOn()" (change)="shareOn.set(!shareOn())" />
            Compartir con mi equipo. Cada usuario verá solo los datos que su SecurityContext permite.
          </label>
          <div class="actions">
            <button type="button" (click)="saveOpen.set(false)">Cancelar</button>
            <button type="button" class="primary" (click)="confirmSave()">Guardar</button>
          </div>
        </div>
      </div>
    }

    @if (toast(); as message) {
      <div class="toast">{{ message }}</div>
    }
  `,
  styles: [`
    .designer { display: flex; min-height: calc(100vh - 60px); }
    .workspace { flex: 1; display: flex; flex-direction: column; }
    .toolbar { display: flex; justify-content: flex-end; gap: 8px; padding: 18px 28px; background: var(--color-surface-muted); border-bottom: 1px solid var(--color-border); }
    .toolbar .primary { background: var(--color-accent); color: var(--color-surface); border: none; padding: 11px 20px; cursor: pointer; }
    .toolbar button:not(.primary) { background: transparent; border: 1px solid var(--color-input-border); padding: 10px 16px; cursor: pointer; }
    .results { flex: 1; padding: 28px; }
    .modal-backdrop { position: fixed; inset: 0; background: rgba(23,20,15,0.45); display: flex; align-items: center; justify-content: center; }
    .modal { background: var(--color-surface); border: 1px solid var(--color-border); width: 480px; padding: 24px; }
    .modal label { display: block; margin: 16px 0; }
    .modal input[type="text"] { width: 100%; box-sizing: border-box; padding: 10px; border: 1px solid var(--color-input-border); }
    .actions { display: flex; justify-content: flex-end; gap: 10px; }
    .actions .primary { background: var(--color-accent); color: var(--color-surface); border: none; padding: 11px 20px; cursor: pointer; }
    .toast { position: fixed; bottom: 28px; left: 50%; transform: translateX(-50%); background: var(--color-dark-surface); color: var(--color-surface); padding: 14px 22px; }
  `],
})
export class DesignerPageComponent {
  readonly state = inject(DesignerStateService);

  readonly saveOpen = signal(false);
  readonly saveName = signal('Actividad diaria por vehículo');
  readonly shareOn = signal(true);
  readonly toast = signal<string | null>(null);

  onNameInput(event: Event): void {
    this.saveName.set((event.target as HTMLInputElement).value);
  }

  confirmSave(): void {
    this.saveOpen.set(false);
    this.toast.set(`${this.saveName()} · guardado`);
    setTimeout(() => this.toast.set(null), 2600);
  }
}
```

Update `web-portal/libs/web/feature-designer/src/index.ts` to add:

```typescript
export * from './lib/designer-page.component';
```

- [ ] **Step 4: Wire the route**

Modify `web-portal/apps/web/src/app/app.routes.ts`: replace the `path: 'designer'` entry:

```typescript
{
  path: 'designer',
  loadComponent: () => import('@web-portal/feature-designer').then((m) => m.DesignerPageComponent),
  title: 'Designer · CL2 Reporting',
},
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test feature-designer
```

Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add libs/web/feature-designer apps/web/src/app/app.routes.ts
git commit -m "feat(feature-designer): assemble Designer page with save modal and route it"
```

---

## Task 13: `libs/web/dev-harness` — POC harness panel, dev-only

**Files:**
- Create: `web-portal/libs/web/dev-harness/src/lib/harness-panel.component.ts`
- Create: `web-portal/libs/web/dev-harness/src/lib/harness-panel.component.spec.ts`
- Create: `web-portal/libs/web/dev-harness/src/index.ts`
- Modify: `web-portal/libs/web/feature-designer/src/lib/designer-page.component.ts`

**Interfaces:**
- Consumes: `DesignerStateService` (Task 9).
- Produces (import path `@web-portal/dev-harness`): `HarnessPanelComponent` (standalone, selector `web-harness-panel`).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library dev-harness \
  --directory=libs/web/dev-harness \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/dev-harness \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/dev-harness/src/lib/harness-panel.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { HarnessPanelComponent } from './harness-panel.component';
import { DesignerStateService } from '@web-portal/feature-designer';

describe('HarnessPanelComponent', () => {
  let fixture: ComponentFixture<HarnessPanelComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [HarnessPanelComponent] }).compileComponents();
    fixture = TestBed.createComponent(HarnessPanelComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
  });

  it('the "large historical → async" button simulates async', () => {
    const button: HTMLButtonElement = fixture.nativeElement.querySelector('[data-testid="sim-async"]');
    button.click();
    expect(state.run().status).toBe('async');
  });

  it('the "query timeout" button simulates the timeout error', () => {
    const button: HTMLButtonElement = fixture.nativeElement.querySelector('[data-testid="sim-timeout"]');
    button.click();
    const run = state.run();
    expect(run.status).toBe('error');
    if (run.status === 'error') expect(run.error.code).toBe('QUERY_TIMEOUT');
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test dev-harness
```

Expected: FAIL — cannot find `./harness-panel.component`.

- [ ] **Step 4: Implement the component**

Create `web-portal/libs/web/dev-harness/src/lib/harness-panel.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component, inject } from '@angular/core';
import { DesignerStateService } from '@web-portal/feature-designer';

@Component({
  selector: 'web-harness-panel',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="harness">
      <p class="label">POC HARNESS</p>
      <button type="button" (click)="state.execute(true)">warm cache</button>
      <button type="button" (click)="state.execute(false)">cold cache</button>
      <button type="button" data-testid="sim-async" (click)="state.simulateAsync()">large historical → async</button>
      <button type="button" data-testid="sim-timeout" (click)="state.simulateError('timeout')">query timeout</button>
      <button type="button" (click)="state.simulateError('provider-unavailable')">cube unavailable</button>
      <button type="button" (click)="state.simulateError('forbidden')">dataset prohibido</button>
    </div>
  `,
  styles: [`
    .harness { display: flex; align-items: center; gap: 12px; padding: 12px 28px; background: var(--color-dark-surface); flex-wrap: wrap; }
    .label { font-family: var(--font-mono); font-size: 11px; letter-spacing: 0.14em; color: var(--color-dark-text-accent); }
    button { font-family: var(--font-mono); font-size: 11px; background: transparent; border: 1px solid var(--color-dark-border); color: var(--color-dark-text-muted); padding: 6px 11px; cursor: pointer; }
  `],
})
export class HarnessPanelComponent {
  readonly state = inject(DesignerStateService);
}
```

Update `web-portal/libs/web/dev-harness/src/index.ts`:

```typescript
export * from './lib/harness-panel.component';
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
pnpm nx test dev-harness
```

Expected: PASS.

- [ ] **Step 6: Mount it conditionally in the Designer page, dev-only**

Modify `web-portal/libs/web/feature-designer/src/lib/designer-page.component.ts`: add `isDevMode` to the `@angular/core` import, add a `harnessComponent` signal loaded via dynamic `import()` guarded by `isDevMode()`, and render it at the bottom of the template. Apply this diff:

```typescript
import { ChangeDetectionStrategy, Component, inject, isDevMode, signal, Type } from '@angular/core';
```

Add inside the class body:

```typescript
  readonly harnessComponent = signal<Type<unknown> | null>(null);

  constructor() {
    if (isDevMode()) {
      import('@web-portal/dev-harness').then((m) => this.harnessComponent.set(m.HarnessPanelComponent));
    }
  }
```

Add to the template, just before the closing `</div>` of `.designer`, inside `.workspace`, after `.results`:

```html
    @if (harnessComponent(); as harness) {
      <ng-container *ngComponentOutlet="harness" />
    }
```

Add `NgComponentOutlet` to the component's `imports` array (from `@angular/common`).

Because `isDevMode()` is `false` in a production build, the dynamic `import('@web-portal/dev-harness')` branch is never executed at runtime in production, and bundlers treat `isDevMode()`-guarded dead branches as eligible for chunk exclusion — verify this holds in Task 16 by inspecting the production build output.

- [ ] **Step 7: Run the feature-designer tests to confirm nothing broke**

```bash
pnpm nx test feature-designer
```

Expected: PASS.

- [ ] **Step 8: Commit**

```bash
git add libs/web/dev-harness libs/web/feature-designer
git commit -m "feat(dev-harness): port POC harness panel as a dev-only lazy panel"
```

---

## Task 14: `feature-admin` — Modelo semántico screen

**Files:**
- Create: `web-portal/libs/web/feature-admin/src/lib/admin.component.ts`
- Create: `web-portal/libs/web/feature-admin/src/lib/admin.component.spec.ts`
- Create: `web-portal/libs/web/feature-admin/src/index.ts`
- Modify: `web-portal/apps/web/src/app/app.routes.ts` (route `'admin'`)

**Interfaces:**
- Consumes: `ADMIN_DIMENSION_FIXTURES`, `ADMIN_METRIC_FIXTURES` from `@web-portal/mock-data` (Task 5); `BadgeComponent` from `@web-portal/ui` (Task 6).
- Produces: `AdminComponent` (standalone, selector `web-admin`).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library feature-admin \
  --directory=libs/web/feature-admin \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/feature-admin \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/feature-admin/src/lib/admin.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { AdminComponent } from './admin.component';

describe('AdminComponent', () => {
  let fixture: ComponentFixture<AdminComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [AdminComponent] }).compileComponents();
    fixture = TestBed.createComponent(AdminComponent);
    fixture.detectChanges();
  });

  it('lists 5 dimensions and 5 metrics with their physical mapping', () => {
    expect(fixture.nativeElement.querySelectorAll('[data-testid="admin-dimension-row"]').length).toBe(5);
    expect(fixture.nativeElement.querySelectorAll('[data-testid="admin-metric-row"]').length).toBe(5);
    expect(fixture.nativeElement.textContent).toContain('unit_daily_activity.plate');
    expect(fixture.nativeElement.textContent).toContain('SUM(distance_km)');
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test feature-admin
```

Expected: FAIL — cannot find `./admin.component`.

- [ ] **Step 4: Implement the component**

Create `web-portal/libs/web/feature-admin/src/lib/admin.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component } from '@angular/core';
import { BadgeComponent } from '@web-portal/ui';
import { ADMIN_DIMENSION_FIXTURES, ADMIN_METRIC_FIXTURES } from '@web-portal/mock-data';

@Component({
  selector: 'web-admin',
  standalone: true,
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="admin">
      <p class="eyebrow">ADMINISTRACIÓN</p>
      <h1>Modelo semántico</h1>
      <div class="columns">
        <div class="card">
          <p class="card-title">DIMENSIONS · MAPEO FÍSICO</p>
          @for (dimension of dimensions; track dimension.name) {
            <div class="row" data-testid="admin-dimension-row">
              <span>{{ dimension.name }}</span>
              <span class="mono">{{ dimension.mapping }}</span>
              <web-badge [state]="dimension.state" [tone]="dimension.state === 'activo' ? 'positive' : 'warning'" />
            </div>
          }
        </div>
        <div class="card">
          <p class="card-title">METRICS · AGREGACIÓN</p>
          @for (metric of metrics; track metric.name) {
            <div class="row" data-testid="admin-metric-row">
              <span>{{ metric.name }}</span>
              <span class="mono">{{ metric.mapping }}</span>
              <web-badge [state]="metric.state" [tone]="metric.state === 'activo' ? 'positive' : 'warning'" />
            </div>
          }
        </div>
      </div>
    </main>
  `,
  styles: [`
    .admin { padding: 40px 48px 64px; max-width: 1400px; margin: 0 auto; }
    .eyebrow { font-family: var(--font-mono); font-size: 12px; letter-spacing: 0.14em; color: var(--color-accent); }
    .columns { display: grid; grid-template-columns: 1fr 1fr; gap: 28px; margin-top: 28px; }
    .card { background: var(--color-surface); border: 1px solid var(--color-border); }
    .card-title { font-family: var(--font-mono); font-size: 11px; letter-spacing: 0.12em; color: var(--color-text-secondary); margin: 0; padding: 14px 22px; border-bottom: 1px solid var(--color-border); background: var(--color-surface-muted); }
    .row { display: grid; grid-template-columns: 1.1fr 1.4fr 0.7fr; gap: 16px; padding: 14px 22px; border-bottom: 1px solid var(--color-border-muted); align-items: center; }
    .mono { font-family: var(--font-mono); font-size: 12px; color: var(--color-text-secondary); }
  `],
})
export class AdminComponent {
  readonly dimensions = ADMIN_DIMENSION_FIXTURES;
  readonly metrics = ADMIN_METRIC_FIXTURES;
}
```

Update `web-portal/libs/web/feature-admin/src/index.ts`:

```typescript
export * from './lib/admin.component';
```

- [ ] **Step 5: Wire the route**

Modify `web-portal/apps/web/src/app/app.routes.ts`: replace the `path: 'admin'` entry:

```typescript
{
  path: 'admin',
  loadComponent: () => import('@web-portal/feature-admin').then((m) => m.AdminComponent),
  title: 'Modelo semántico · CL2 Reporting',
},
```

- [ ] **Step 6: Run the test to verify it passes**

```bash
pnpm nx test feature-admin
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add libs/web/feature-admin apps/web/src/app/app.routes.ts
git commit -m "feat(feature-admin): port Modelo semántico screen against mock fixtures"
```

---

## Task 15: `feature-evidence` — Evidencia PoC scorecard screen

**Files:**
- Create: `web-portal/libs/web/feature-evidence/src/lib/evidence.component.ts`
- Create: `web-portal/libs/web/feature-evidence/src/lib/evidence.component.spec.ts`
- Create: `web-portal/libs/web/feature-evidence/src/index.ts`
- Modify: `web-portal/apps/web/src/app/app.routes.ts` (route `'evidence'`)

**Interfaces:**
- Consumes: `HYPOTHESIS_FIXTURES`, `SCENARIO_FIXTURES` from `@web-portal/mock-data` (Task 5); `BadgeComponent` from `@web-portal/ui` (Task 6).
- Produces: `EvidenceComponent` (standalone, selector `web-evidence`).

- [ ] **Step 1: Generate the lib**

```bash
pnpm nx g @nx/angular:library feature-evidence \
  --directory=libs/web/feature-evidence \
  --standalone \
  --unitTestRunner=jest \
  --importPath=@web-portal/feature-evidence \
  --no-interactive
```

- [ ] **Step 2: Write the failing test**

Create `web-portal/libs/web/feature-evidence/src/lib/evidence.component.spec.ts`:

```typescript
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { EvidenceComponent } from './evidence.component';

describe('EvidenceComponent', () => {
  let fixture: ComponentFixture<EvidenceComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [EvidenceComponent] }).compileComponents();
    fixture = TestBed.createComponent(EvidenceComponent);
    fixture.detectChanges();
  });

  it('lists all 8 hypotheses', () => {
    expect(fixture.nativeElement.querySelectorAll('[data-testid="hypothesis-row"]').length).toBe(8);
  });

  it('lists all 5 benchmark scenarios with cold/warm labels', () => {
    const rows = fixture.nativeElement.querySelectorAll('[data-testid="scenario-row"]');
    expect(rows.length).toBe(5);
    expect(fixture.nativeElement.textContent).toContain('cold 38.0 s');
    expect(fixture.nativeElement.textContent).toContain('warm 9.4 s');
  });
});
```

- [ ] **Step 3: Run it to verify it fails**

```bash
pnpm nx test feature-evidence
```

Expected: FAIL — cannot find `./evidence.component`.

- [ ] **Step 4: Implement the component**

Create `web-portal/libs/web/feature-evidence/src/lib/evidence.component.ts`:

```typescript
import { ChangeDetectionStrategy, Component } from '@angular/core';
import { BadgeComponent } from '@web-portal/ui';
import { HYPOTHESIS_FIXTURES, SCENARIO_FIXTURES } from '@web-portal/mock-data';

@Component({
  selector: 'web-evidence',
  standalone: true,
  imports: [BadgeComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <main class="evidence">
      <p class="eyebrow">EVIDENCIA DE LA POC</p>
      <h1>Scorecard</h1>
      <div class="columns">
        <div class="card">
          <p class="card-title">HIPÓTESIS</p>
          @for (hypothesis of hypotheses; track hypothesis.id) {
            <div class="row" data-testid="hypothesis-row">
              <span class="mono">{{ hypothesis.id }}</span>
              <span>{{ hypothesis.label }}</span>
              <web-badge [state]="hypothesis.state" [tone]="toneFor(hypothesis.state)" />
            </div>
          }
        </div>
        <div class="card">
          <p class="card-title">LATENCIA POR ESCENARIO · COLD / WARM</p>
          @for (scenario of scenarios; track scenario.id) {
            <div class="scenario-row" data-testid="scenario-row">
              <span class="mono">{{ scenario.id }}</span>
              <span class="mono">cold {{ scenario.coldSeconds.toFixed(1) }} s · warm {{ scenario.warmSeconds.toFixed(1) }} s</span>
            </div>
          }
        </div>
      </div>
    </main>
  `,
  styles: [`
    .evidence { padding: 40px 48px 64px; max-width: 1400px; margin: 0 auto; }
    .eyebrow { font-family: var(--font-mono); font-size: 12px; letter-spacing: 0.14em; color: var(--color-accent); }
    .columns { display: grid; grid-template-columns: 1.3fr 1fr; gap: 28px; margin-top: 28px; }
    .card { background: var(--color-surface); border: 1px solid var(--color-border); }
    .card-title { font-family: var(--font-mono); font-size: 11px; letter-spacing: 0.12em; color: var(--color-text-secondary); margin: 0; padding: 14px 22px; border-bottom: 1px solid var(--color-border); background: var(--color-surface-muted); }
    .row { display: grid; grid-template-columns: 50px 1fr 110px; gap: 16px; padding: 14px 22px; border-bottom: 1px solid var(--color-border-muted); align-items: center; }
    .scenario-row { display: flex; justify-content: space-between; padding: 14px 22px; border-bottom: 1px solid var(--color-border-muted); }
    .mono { font-family: var(--font-mono); font-size: 12px; }
  `],
})
export class EvidenceComponent {
  readonly hypotheses = HYPOTHESIS_FIXTURES;
  readonly scenarios = SCENARIO_FIXTURES;

  toneFor(state: string): 'positive' | 'warning' | 'negative' {
    if (state === 'PASS') return 'positive';
    if (state === 'EN CURSO' || state === 'PARCIAL') return 'warning';
    return 'negative';
  }
}
```

Update `web-portal/libs/web/feature-evidence/src/index.ts`:

```typescript
export * from './lib/evidence.component';
```

- [ ] **Step 5: Wire the route**

Modify `web-portal/apps/web/src/app/app.routes.ts`: replace the `path: 'evidence'` entry, and delete the now-unused `PlaceholderComponent` and its import from the top of the file since all four routes now point at real feature components:

```typescript
{
  path: 'evidence',
  loadComponent: () => import('@web-portal/feature-evidence').then((m) => m.EvidenceComponent),
  title: 'Evidencia PoC · CL2 Reporting',
},
```

- [ ] **Step 6: Run the test to verify it passes**

```bash
pnpm nx test feature-evidence
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add libs/web/feature-evidence apps/web/src/app/app.routes.ts
git commit -m "feat(feature-evidence): port Evidencia PoC scorecard screen"
```

---

## Task 16: End-to-end coverage across all four screens

**Files:**
- Modify: `web-portal/apps/web-e2e/src/example.spec.ts` (rename to `web-portal/apps/web-e2e/src/navigation.spec.ts`)

**Interfaces:**
- Consumes: the running `apps/web` dev server (Playwright's Nx-generated config already points at it).

- [ ] **Step 1: Replace the default e2e test**

Delete `web-portal/apps/web-e2e/src/example.spec.ts` and create `web-portal/apps/web-e2e/src/navigation.spec.ts`:

```typescript
import { test, expect } from '@playwright/test';

test('navigates the four non-mobile screens', async ({ page }) => {
  await page.goto('/');
  await expect(page.locator('h1')).toHaveText('Reportes');

  await page.getByRole('link', { name: 'Designer' }).click();
  await expect(page).toHaveURL(/\/designer$/);

  await page.getByRole('link', { name: 'Modelo semántico' }).click();
  await expect(page.locator('h1')).toHaveText('Modelo semántico');

  await page.getByRole('link', { name: 'Evidencia PoC' }).click();
  await expect(page.locator('h1')).toHaveText('Scorecard');
});

test('the dev harness drives the Designer through async and error states', async ({ page }) => {
  await page.goto('/designer');

  await page.getByRole('button', { name: 'large historical → async' }).click();
  await expect(page.getByText('EJECUCIÓN ASÍNCRONA')).toBeVisible();

  await page.getByRole('button', { name: 'query timeout' }).click();
  await expect(page.getByText('QUERY_TIMEOUT')).toBeVisible();
});

test('running a query against mock data renders a result table', async ({ page }) => {
  await page.goto('/designer');

  await page.getByRole('button', { name: 'Matrícula' }).click();
  await page.getByRole('button', { name: 'Distancia total' }).click();
  await page.getByRole('button', { name: 'Ejecutar' }).click();

  await expect(page.locator('[data-testid="result-row"]').first()).toBeVisible({ timeout: 3000 });
});
```

- [ ] **Step 2: Run the suite**

```bash
cd web-portal
pnpm nx e2e web-e2e
```

Expected: all three tests PASS.

- [ ] **Step 3: Verify the dev-harness is excluded from the production build**

```bash
pnpm nx build web --configuration=production
grep -rl "POC HARNESS" dist/apps/web || echo "dev-harness not found in production bundle (expected)"
```

Expected: the `grep` finds nothing and the fallback message prints — confirming `HarnessPanelComponent`'s template string is not present in the production output.

- [ ] **Step 4: Commit**

```bash
git add apps/web-e2e
git commit -m "test(web-e2e): cover navigation, dev-harness states, and a mock query run"
```

---

## Task 17: `web-portal/README.md`

**Files:**
- Create: `web-portal/README.md`

**Interfaces:** none (documentation only).

- [ ] **Step 1: Write the README**

Create `web-portal/README.md`:

```markdown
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
```

- [ ] **Step 2: Commit**

```bash
git add web-portal/README.md
git commit -m "docs(web-portal): add setup/run/test/build README"
```

---

## Plan Self-Review

**Spec coverage:**
- Nx + pnpm workspace at `web-portal/` with `apps/web` + `apps/bff` — Tasks 1, 2.
- `libs/shared/semantic-types` mirroring the Java records — Task 3.
- `libs/web/design-tokens` — Task 4.
- `libs/web/mock-data` behind an injectable-interface seam — Task 5.
- `libs/web/ui` — Task 6.
- Catálogo, Designer (state machine + picker + results + save/toast), Modelo semántico, Evidencia PoC — Tasks 7-12, 14, 15.
- `libs/web/dev-harness`, dev-only, excluded from prod bundle — Task 13, verified in Task 16 Step 3.
- Jest unit tests throughout; Playwright e2e without Docker — Task 16.
- `web-portal/README.md` with pnpm/nx commands — Task 17.
- Explicitly out of scope per the spec (OIDC, real backend calls, `ReportDefinition` persistence, Mobile, Compose/K8s integration) — none of these are touched by any task above.

**Placeholder scan:** no "TBD"/"TODO" strings; every step carries real, runnable code or an exact command.

**Type consistency:** `DesignerRunState` is defined once in Task 9 and consumed identically (via `state.run().status` discrimination) in Tasks 11, 12, 13. `TypedError` and `ERROR_FIXTURES` keys (`'timeout' | 'provider-unavailable' | 'forbidden'`) are defined in Task 5 and used with the same three string literals in Tasks 9, 11, 13, 16. `CatalogDataset`/`CatalogDimension`/`CatalogMetric` are defined once in Task 5 and consumed by their exact shape in Tasks 9 and 10. Import paths (`@web-portal/shared/semantic-types`, `@web-portal/mock-data`, `@web-portal/ui`, `@web-portal/feature-designer`, `@web-portal/dev-harness`) are declared once per lib (in that lib's own task) and reused verbatim by every consuming task.

**Scope check:** single subsystem (web-portal scaffolding), 17 tasks, each independently testable and committed — matches the spec's own scope boundary. No task reaches into `reporting-service`, `compose.yaml`, or persistence.
