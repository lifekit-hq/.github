import {defineConfig, devices} from '@playwright/test';

// The caller config smoke-self-test.yml hands to the shared smoke.yml, shaped like a real
// caller's live config: one retry in CI with a trace on it. The failure screenshot shows the
// password field masked, so it is the one result that holds no typed secret and must still be
// uploaded.
export default defineConfig({
  testDir: './e2e',
  forbidOnly: !!process.env['CI'],
  retries: process.env['CI'] ? 1 : 0,
  workers: 1,
  use: {
    baseURL: process.env['E2E_LIVE_BASE_URL'],
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
  },
  projects: [
    {
      name: 'chromium',
      use: {...devices['Desktop Chrome']},
    },
  ],
});
