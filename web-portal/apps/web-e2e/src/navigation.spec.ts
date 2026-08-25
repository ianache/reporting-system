import { test, expect } from '@playwright/test';

// The SPA pulls Archivo / Roboto Mono from Google Fonts. The scaffolding spec
// requires the e2e suite to run with no external service, and a render-blocking
// third-party stylesheet otherwise stalls first paint (Firefox especially) on an
// offline or slow CI agent. The fonts are purely cosmetic, so stub them out.
test.beforeEach(async ({ page }) => {
  await page.route(/fonts\.(googleapis|gstatic)\.com/, (route) =>
    route.abort(),
  );
});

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

test('the dev harness drives the Designer through async and error states', async ({
  page,
}) => {
  await page.goto('/designer');

  await page.getByRole('button', { name: 'large historical → async' }).click();
  await expect(page.getByText('EJECUCIÓN ASÍNCRONA')).toBeVisible();

  await page.getByRole('button', { name: 'query timeout' }).click();
  await expect(page.getByText('QUERY_TIMEOUT')).toBeVisible();
});

test('running a query against mock data renders a result table', async ({
  page,
}) => {
  await page.goto('/designer');

  await page.getByRole('button', { name: 'Matrícula' }).click();
  await page.getByRole('button', { name: 'Distancia total' }).click();
  await page.getByRole('button', { name: 'Ejecutar' }).click();

  // The mock data source simulates a ~1.3 s cold-cache round trip, so the
  // budget has to clear that with room to spare on a loaded CI agent.
  await expect(page.locator('[data-testid="result-row"]').first()).toBeVisible({
    timeout: 10_000,
  });
});
