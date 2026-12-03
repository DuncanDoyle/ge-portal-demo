// @ts-check
const { test, expect } = require('@playwright/test');
const { ADMIN_URL, PORTAL_URL } = require('./env');

const MARKER = '.smoke-test-marker';

test('every admin UI page loads without console errors', async ({ page }) => {
  await page.goto(ADMIN_URL + '/');
  await page.locator('a[href^="/"]').first().waitFor();
  const hrefs = [...new Set(await page.$$eval('a[href^="/"]', (as) => as.map((a) => a.getAttribute('href') || '/')))];
  expect(hrefs.length).toBeGreaterThan(1);

  for (const href of hrefs) {
    const errors = [];
    const onConsole = (m) => m.type() === 'error' && errors.push(m.text());
    page.on('console', onConsole);
    page.on('pageerror', onConsole);
    await page.goto(ADMIN_URL + href, { waitUntil: 'networkidle' });
    page.off('console', onConsole);
    page.off('pageerror', onConsole);
    expect.soft(errors, `console errors on ${href}`).toEqual([]);
  }
});

// Saving custom CSS runs the CSS check in the admin server, which uses Node.js and the css package.
async function saveCss(page, css) {
  await page.goto(ADMIN_URL + '/portals/default/petstore-portal');
  await page.getByText('Advanced Portal Customization').first().click();
  await page.locator('.CodeMirror, .monaco-editor, textarea, [contenteditable="true"]').first().click();
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  if (css) await page.keyboard.type(css);
  const saved = page.waitForResponse((r) => r.url().endsWith('/StoreCustomCss'));
  await page.getByRole('button', { name: 'Save' }).click();
  return (await saved).headers()['grpc-status'] || '0';
}

test('custom CSS: invalid CSS is rejected, valid CSS shows on the portal', async ({ page }) => {
  try {
    expect(await saveCss(page, 'a { color: red'), 'gRPC status for invalid CSS').toBe('3');
    expect(await saveCss(page, `${MARKER} { color: #2196C9; }`), 'gRPC status for valid CSS').toBe('0');
    await expect(async () => {
      await page.goto(PORTAL_URL + '/');
      const styles = await page.locator('style').allTextContents();
      expect(styles.some((s) => s.includes(MARKER))).toBe(true);
    }).toPass();
  } finally {
    await saveCss(page, '');
  }
});
