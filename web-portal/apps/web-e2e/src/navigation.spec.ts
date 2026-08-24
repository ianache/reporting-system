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
