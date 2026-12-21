import {expect, test} from '@playwright/test';

// A smoke sign-in that is refused, as a live smoke is when its password is wrong: it types the
// smoke email and password into a Logto-shaped form, then waits for a dashboard that never comes.
// The form is set in place, so the journey needs no deployed stack. Playwright then writes the
// typed values into error-context.md and the retry's trace.zip.
const EMAIL = process.env['E2E_LIVE_LOGTO_EMAIL'];
const PASSWORD = process.env['E2E_LIVE_LOGTO_PASSWORD'];

test('signs in as the smoke user', async ({page}) => {
  if (!EMAIL || !PASSWORD) {
    throw new Error('E2E_LIVE_LOGTO_EMAIL and E2E_LIVE_LOGTO_PASSWORD must both be set.');
  }
  await page.setContent(`
    <form>
      <label>Email <input name="identifier" type="email"></label>
      <label>Password <input name="password" type="password"></label>
      <button type="button" onclick="document.querySelector('[role=alert]').hidden = false">Sign in</button>
      <p role="alert" hidden>Incorrect account or password</p>
    </form>`);
  await page.locator('input[name="identifier"]').fill(EMAIL);
  await page.locator('input[name="password"]').fill(PASSWORD);
  await page.getByRole('button', {name: 'Sign in'}).click();
  await expect(page.getByRole('heading', {name: 'Dashboard'})).toBeVisible({timeout: 2_000});
});
