// `design-tokens` is an SCSS-only library: the single source of truth for the
// palette, typography and spacing lives in `./lib/tokens.scss` and is consumed
// with `@use` (SCSS cannot resolve Nx TypeScript path aliases, so `apps/web`
// declares the graph edge via `implicitDependencies` in its `project.json`).
// There is intentionally no TypeScript surface to keep from duplicating the
// token values in a second, drift-prone place.
export {};
