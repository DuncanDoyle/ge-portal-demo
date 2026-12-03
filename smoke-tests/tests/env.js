// Where the portal and the admin UI are reachable, and who logs in. run.sh opens these port-forwards.
const PORTAL_URL = process.env.PORTAL_URL || 'http://petstore.localhost:18080';
const ADMIN_URL = process.env.ADMIN_URL || 'http://localhost:18081';
const PORTAL_USER = process.env.PORTAL_USER || 'dev1';
const PORTAL_PW = process.env.PORTAL_PW;
if (!PORTAL_PW) throw new Error('Set PORTAL_PW to the portal password of ' + PORTAL_USER);

async function login(page) {
  await page.goto(PORTAL_URL + '/');
  await page.getByRole('link', { name: /log ?in/i }).first().click();
  await page.locator('input[type="text"]').first().fill(PORTAL_USER);
  await page.locator('input[type="password"]').first().fill(PORTAL_PW);
  await page.locator('button:has-text("Log")').first().click();
  await page.getByLabel('User information flyout').filter({ hasText: PORTAL_USER }).waitFor();
}

module.exports = { PORTAL_URL, ADMIN_URL, PORTAL_USER, login };
