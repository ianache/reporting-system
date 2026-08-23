# Web Portal — Scaffolding y organización de código

**Fecha:** 2026-08-23
**Estado:** Aprobado para planificación
**ADRs relacionados:** ADR-002, ADR-005, ADR-007, ADR-008, ADR-009

## Propósito

Portar el mockup `design-system/project/Plataforma Reporting CL2.dc.html`
(Catálogo, Designer, Modelo semántico, Evidencia PoC) a una base de código
real, navegable, bajo un nuevo directorio `web-portal/`, estableciendo la
estructura Angular 22 + NestJS definida en ADR-007/ADR-008. Este documento
cubre **solo la organización del código** — estructura de carpetas, tooling
de monorepo, y cómo el primer hito queda navegable con datos mockeados. El
cableado a `reporting-service` real, la persistencia de `ReportDefinition`, la
sesión OIDC y la pantalla Móvil quedan explícitamente fuera de esta spec (ver
sección "Fuera de alcance").

`design-system/project/PoC Semantic Layer CL2.dc.html` **no** es parte de este
trabajo: es una presentación tipo slide-deck (título de portada, ~45
secciones), no una aplicación.

## Contexto

- ADR-007 define el stack (Angular 22 SPA + NestJS como BFF con sesión
  httpOnly y token relay hacia `reporting-service`) y el límite de
  anti-corrupción heredado de ADR-002 (NestJS habla el contrato canónico
  `SemanticQuery`/`SemanticResult`, no un DSL propio).
- ADR-008 define la máquina de estados del Designer
  (`idle | running | done | async | error`) y que los chips de
  `CanonicalSemanticQuery` se derivan de un único modelo tipado de query.
- ADR-009 excluye explícitamente la pantalla Móvil de esta iteración.
- El repo no tiene hoy un `package.json` raíz; cada módulo (`reporting-service`
  con Maven, `lakehouse/generator` con `requirements.txt`) es autocontenido.
  `web-portal/` sigue ese mismo patrón como un workspace pnpm+Nx propio.

## Estructura del workspace

```text
web-portal/
├── apps/
│   ├── web/                    Angular 22 — SPA de escritorio
│   └── bff/                    NestJS — solo health check en este hito
├── libs/
│   ├── web/
│   │   ├── design-tokens/      SCSS/CSS custom properties: paleta, tipografía (Archivo/Roboto Mono), spacing
│   │   ├── ui/                 componentes compartidos (chip, botón, tabla, tabs, modal, toast...)
│   │   ├── mock-data/          fixtures del mockup (datasets, dimensions, metrics, filas base) tras una interfaz de datos
│   │   ├── feature-catalog/    pantalla "Catálogo"
│   │   ├── feature-designer/   pantalla "Designer" — incluye la máquina de estados de ADR-008
│   │   ├── feature-admin/      pantalla "Modelo semántico"
│   │   ├── feature-evidence/   pantalla "Evidencia PoC"
│   │   └── dev-harness/        panel "POC HARNESS" — gated por flag de entorno, ausente del build de producción
│   └── shared/
│       └── semantic-types/     tipos TS que espejan `SemanticQuery`/`SemanticResult`/`SemanticDataset` (Java), consumidos por `web` y `bff`
├── nx.json
├── pnpm-workspace.yaml
├── package.json
├── tsconfig.base.json
└── README.md                   comandos pnpm/nx (install, serve web, serve bff, test, e2e)
```

Nombres de carpetas/módulos en inglés, consistente con
`com.comsatel.cl2.reporting.*` en `reporting-service`. El texto de UI
permanece en español, igual que el mockup — sin librería de i18n en este
hito.

## Componentes

### `apps/web` (Angular 22)

SPA de escritorio con cuatro rutas/features: catálogo, designer, admin,
evidence. Usa componentes standalone y `signals`/`computed` para estado
(ADR-008), sin NgRx. Consume estilos desde `libs/web/design-tokens` y
componentes desde `libs/web/ui`.

### `apps/bff` (NestJS)

Nace con un único endpoint de salud (`/health`). No implementa todavía la
sesión OIDC contra Keycloak, el token relay ni ningún passthrough hacia
`reporting-service` — esas piezas son objeto de una spec de cableado
posterior (ADR-007). Existir desde ahora fija la estructura de dos apps de
ADR-007 y evita una migración de carpetas más adelante.

### `libs/web/mock-data`

Reproduce los datos fijos del mockup (`DATASETS`, `DIMS`, `METRICS`, filas
base, catálogo de reportes de ejemplo, escenarios de error tipados) detrás de
una interfaz de datos inyectable (p. ej. `ReportsDataSource`,
`SemanticQueryDataSource`). Las respuestas pueden simular latencia (como el
`setTimeout` del mockup) para que los estados `running`/`async` del Designer
sean observables sin backend.

### `libs/web/dev-harness`

Reimplementa el footer "POC HARNESS" del mockup (simular caché fría/caliente,
mover a async, forzar timeout/proveedor caído/dataset prohibido, alternar
`CubeSemanticProvider`/`MockSemanticProvider`) como panel de desarrollo. Se
monta solo cuando un flag de entorno lo habilita (equivalente al
`showHarness` del mockup); el build de producción no lo incluye.

### `libs/shared/semantic-types`

Tipos TypeScript que replican los contratos canónicos de
`reporting-service` (`SemanticQuery`, `SemanticResult`, `SemanticDataset`,
`SemanticDimension`, `SemanticMetric`, `SemanticFilter`, `SemanticSort`).
Es la pieza que permite que `feature-designer` construya "un único modelo de
query" (ADR-008) y que, cuando exista el cableado real, `apps/bff` hable el
mismo contrato sin traducirlo — extendiendo el límite de anti-corrupción de
ADR-002 al frontend.

## Flujo de datos de este hito

```text
feature-catalog / feature-designer / feature-admin / feature-evidence
              ↓ (inyección de dependencia)
   interfaz de datos (p. ej. ReportsDataSource)
              ↓ (implementación de este hito)
        libs/web/mock-data
```

Cuando exista una spec de cableado real, se añade una segunda implementación
de la misma interfaz que llame a `apps/bff` (y este a `reporting-service`);
los componentes de features no cambian, solo la provisión de dependencias en
el bootstrap de `apps/web`. Esto hace que el hito actual sea completamente
navegable y testeable sin Docker Compose ni ningún servicio backend corriendo.

## Manejo de errores

Los estados de error tipados del Designer (`timeout`, `proveedor no
disponible`, `dataset prohibido`) ya están cubiertos por el mock harness:
`libs/web/mock-data` expone las mismas variantes de error que hoy están
hardcodeadas en el mockup (`ERRORS.timeout`, `ERRORS.cube`,
`ERRORS.forbidden`), y `feature-designer` las renderiza a través de la
máquina de estados de ADR-008 (`error` con código, HTTP status, título,
cuerpo y trace simulado). No hay manejo de errores de red real en este hito
porque no hay llamadas de red reales.

## Testing

- **Unit:** Jest (default de Nx) para `apps/web`, `apps/bff` y cada lib.
- **E2E:** Playwright (default de Nx) sobre `apps/web`, ejercitando las
  cuatro pantallas contra `libs/web/mock-data` — corre completo en CI sin
  Docker Compose ni servicios externos.
- **Lint/format:** ESLint + Prettier, configuración por defecto de Nx.

## Fuera de alcance

- Sesión OIDC real, token relay y cualquier llamada HTTP de `apps/bff` hacia
  `reporting-service` (ADR-007, spec futura).
- Persistencia real de `ReportDefinition`, catálogo y versionado — no existe
  hoy en ningún backend; su ownership no está decidido (ver ADR-005).
- Pantalla Móvil (ADR-009, diferida).
- Integración con `compose.yaml` / Kubernetes.
- Extracción/generalización de `libs/shared/semantic-types` como paquete
  publicado o generado automáticamente desde los records Java — en este hito
  se escriben a mano, espejando el contrato actual.

## Validación

- `pnpm nx serve web` levanta la SPA y permite navegar Catálogo → Designer →
  Modelo semántico → Evidencia PoC, reproduciendo visualmente las cinco
  pantallas no-móvil del mockup.
- El panel "POC HARNESS" permite forzar cada uno de los cinco estados del
  Designer (`idle`, `running`, `async`, `error` ×3 variantes, `done` con
  tabla y gráfico) sin backend.
- `pnpm nx run-many -t test` y `pnpm nx run-many -t e2e` pasan en CI sin
  Docker Compose.
- El build de producción de `apps/web` no incluye `libs/web/dev-harness`.
