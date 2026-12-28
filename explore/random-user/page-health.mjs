// What a step must leave behind. A step fails the run on an uncaught page error, a console error,
// a response of 500 or above, or a main region with nothing in it.

export function watch(page, problems) {
  page.on('pageerror', (error) => problems.push(`uncaught page error: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() !== 'error') return;
    problems.push(`console error: ${message.text()}`);
  });
  page.on('response', (response) => {
    if (response.status() >= 500) problems.push(`response ${response.status()}: ${response.request().method()} ${response.url()}`);
  });
}

// Settled means the network is quiet or three seconds passed; a page that never goes quiet (a
// poll, a stream) is still judged on what it shows.
export async function settle(page) {
  await page.waitForLoadState('networkidle', {timeout: 3000}).catch(() => {});
}

export async function mainIsEmpty(page) {
  const main = page.locator('main, [role="main"]').first();
  if ((await main.count()) === 0) return false;
  return main.evaluate((el) => {
    const text = (el.innerText || '').trim();
    return text === '' && !el.querySelector('img, svg, canvas, video, input, button, a, select, textarea, [role]');
  });
}

// The first problem after the last step, or undefined. The buffer is cleared so one problem
// fails one step only.
export async function verdict(page, problems) {
  await settle(page);
  if (problems.length > 0) return problems.splice(0)[0];
  if (await mainIsEmpty(page)) return 'the main region is empty';
  return undefined;
}
