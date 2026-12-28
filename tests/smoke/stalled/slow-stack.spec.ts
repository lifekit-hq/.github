import {expect, test} from '@playwright/test';

// Journeys that outlast their time, as a caller's first smoke after a deploy did: the first
// fails at once and leaves its screenshot, the second is still waiting for a slow stack when the
// shorter bound tests/smoke/run.sh gives the run runs out. The pages are set in place, so the
// journeys need no deployed stack.
const SLOW_STACK_WAIT_MS = 120_000;

test('lands on the dashboard', async ({page}) => {
  await page.setContent('<h1>Sign in</h1>');
  await expect(page.getByRole('heading', {name: 'Dashboard'})).toBeVisible({timeout: 1_000});
});

test('renders the transaction ledger', async ({page}) => {
  test.setTimeout(SLOW_STACK_WAIT_MS + 30_000);
  await page.setContent('<h1>Dashboard</h1>');
  await expect(page.getByRole('heading', {name: 'Transactions'})).toBeVisible({timeout: SLOW_STACK_WAIT_MS});
});
