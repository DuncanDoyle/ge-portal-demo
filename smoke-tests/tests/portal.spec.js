// @ts-check
const { test, expect } = require('@playwright/test');
const { PORTAL_URL, login } = require('./env');

const PRODUCTS = [
  { title: 'Petstore Product', operations: 4 },
  // Swagger 2.0, so this also checks the conversion to OpenAPI 3.
  { title: 'Kubernetes API (large doc)', operations: 865 },
];

async function runTryItOut(page) {
  // Swagger UI attaches its click handlers late, so wait until the page is quiet.
  await page.waitForLoadState('networkidle');
  const op = page.locator('.opblock-get').first();
  await op.locator('.opblock-summary').click();
  await op.locator('button.try-out__btn').click();
  await op.locator('button.execute').click();
  const status = op.locator('.live-responses-table tbody .response-col_status').first();
  await status.waitFor();
  return (await status.innerText()).trim();
}

for (const product of PRODUCTS) {
  test(`${product.title} shows all ${product.operations} operations`, async ({ page }) => {
    await page.goto(PORTAL_URL + '/apis');
    // Each card's version bar ("... Operations") links to the product page.
    const card = page.locator('.apis-list > div', { hasText: product.title });
    await card.locator('[role="link"]', { hasText: 'Operations' }).first().click();
    await expect(page.locator('.opblock')).toHaveCount(product.operations, { timeout: 60_000 });
  });
}

// Try it out only shows for a logged-in user.
test('Try it out without an API key returns 401', async ({ page }) => {
  await login(page);
  await page.goto(PORTAL_URL + '/apis/default/petstore-product?v=v1');
  expect(await runTryItOut(page)).toBe('401');
});

test('an API key created in the portal works in Try it out', async ({ page }) => {
  await login(page);
  await page.getByLabel('User information flyout').click();
  // A direct goto to /keys/ doesn't load the keys; the user menu does.
  await page.getByRole('link', { name: /^API Keys/ }).click();

  const card = page.locator('.card-container', { hasText: 'Petstore Product' });
  await card.getByText('Petstore Product').first().click();
  const keys = card.locator('.key-card-api-key-container');
  await card.locator('button.key-card-add-key-container').waitFor();
  const before = await keys.count();

  await card.locator('button.key-card-add-key-container').click();
  const name = page.locator('[role="dialog"] input, .modal input, input[placeholder*="name" i]').first();
  if (await name.count()) await name.fill('smoke-test');
  await page.locator('button:has-text("Generate"), button:has-text("Create"), button:has-text("Add")').last().click();
  await expect(keys).toHaveCount(before + 1);

  // The card text overlaps the "show" toggle, so the click goes to the button directly.
  const row = keys.last();
  await row.locator('button[aria-label="Show key"]').dispatchEvent('click');
  await expect(row).not.toContainText('*****');
  const key = (await row.innerText()).match(/[A-Za-z0-9_\-=+/.]{24,}/)?.[0];
  expect(key, 'API key shown in the key card').toBeTruthy();

  await page.goto(PORTAL_URL + '/apis/default/petstore-product?v=v1');
  await page.locator('button.authorize').first().click();
  await page.locator('.modal-ux input[type="text"], .modal-ux input:not([type])').first().fill(/** @type {string} */ (key));
  await page.locator('.modal-ux button.authorize').first().click();
  await page.locator('.modal-ux button.btn-done, .modal-ux button:has-text("Close")').first().click();
  expect(await runTryItOut(page)).toBe('200');
});
