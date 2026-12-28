import {defineConfig, devices} from '@playwright/test';

// The caller config tests/smoke/run.sh hands to smoke.yml's steps for journeys that outlast their
// time: shaped like playwright.live.config.ts, one retry in CI with a trace on it.
export default defineConfig({
  testDir: './stalled',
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
