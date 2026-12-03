// @ts-check
const { defineConfig } = require('@playwright/test');

// One worker: the tests share one portal, and the CSS test changes it for everyone.
module.exports = defineConfig({
  testDir: './tests',
  workers: 1,
  timeout: 120_000,
  expect: { timeout: 30_000 },
  reporter: [['list'], ['html', { open: 'never' }]],
  use: {
    viewport: { width: 1600, height: 1000 },
    screenshot: 'on',
    trace: 'retain-on-failure',
  },
});
