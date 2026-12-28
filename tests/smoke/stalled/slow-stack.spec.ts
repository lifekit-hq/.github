import {expect, test} from '@playwright/test';

// A journey that outlasts its time, as a caller's first smoke after a deploy did: it is still
// waiting for a slow stack when the shorter bound tests/smoke/run.sh gives the run runs out. The
// page is set in place, so the journey needs no deployed stack.
const SLOW_STACK_WAIT_MS = 120_000;

test('renders the transaction ledger', async ({page}) => {
  test.setTimeout(SLOW_STACK_WAIT_MS + 30_000);
  await page.setContent('<h1>Dashboard</h1>');
  await expect(page.getByRole('heading', {name: 'Transactions'})).toBeVisible({timeout: SLOW_STACK_WAIT_MS});
});
