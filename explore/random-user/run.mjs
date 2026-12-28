// The random user of explore.yml: Playwright steered by fast-check's model-based runner.
//
//   EXPLORE_BASE_URL=http://localhost:8080 [EXPLORE_STATE=state.json] [EXPLORE_MINUTES=20]
//   [EXPLORE_SEED=7] [EXPLORE_REPLAY=...] npm --prefix explore run random-user
//
// A run draws random paths of commands for the time budget. The first path that fails is shrunk
// to the shortest one that still fails; the run prints the seed, the path and the command that
// replays it, and keeps a trace of the shortest path. With EXPLORE_REPLAY set to a printed path it
// replays that one path. Exit 1 on a failure, 0 otherwise.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import * as fc from 'fast-check';
import {chromium} from '@playwright/test';
import {watch, verdict} from './page-health.mjs';
import {anyCommand, build, DESKTOP} from './commands.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const baseUrl = process.env.EXPLORE_BASE_URL;
if (!baseUrl) {
  console.error('EXPLORE_BASE_URL is required');
  process.exit(2);
}
const origin = new URL(baseUrl).origin;
const minutes = Number(process.env.EXPLORE_MINUTES || 20);
const seed = Number(process.env.EXPLORE_SEED || 1);
const replaySpecs = process.env.EXPLORE_REPLAY ? JSON.parse(process.env.EXPLORE_REPLAY) : undefined;
const statePath = process.env.EXPLORE_STATE || undefined;
const results = path.resolve(process.env.EXPLORE_RESULTS || 'explore-results');
const MAX_COMMANDS = 30;

fs.mkdirSync(results, {recursive: true});
const browser = await chromium.launch();

async function openSession() {
  const context = await browser.newContext({viewport: DESKTOP, storageState: statePath});
  await context.tracing.start({screenshots: true, snapshots: true});
  // A random click must stay inside the throwaway stack.
  await context.route('**/*', (route) => {
    const request = route.request();
    if (request.isNavigationRequest() && new URL(request.url()).origin !== origin) return route.abort();
    return route.continue();
  });
  const page = await context.newPage();
  context.on('page', (popup) => { if (popup !== page) popup.close().catch(() => {}); });
  page.on('dialog', (dialog) => dialog.dismiss().catch(() => {}));
  const problems = [];
  watch(page, problems);
  const session = {context, page, problems, origin, steps: [], specs: []};
  await page.goto(baseUrl);
  const problem = await verdict(page, problems);
  if (problem) {
    session.steps.push(`open ${baseUrl}`);
    throw Object.assign(new Error(problem), {session});
  }
  return session;
}

// The last failing attempt is the shortest one: shrinking moves to a candidate only when it fails.
let lastFailure;
// The budget ends the search, never a path or its shrinking: once it passes, paths that would run
// are skipped until fast-check has drawn them all, and a failure already found shrinks to the end.
const deadline = Date.now() + minutes * 60_000;
let expired = false;

const property = fc.asyncProperty(fc.commands([anyCommand], {maxCommands: MAX_COMMANDS}), async (commands) => {
  if (!lastFailure && Date.now() > deadline) {
    expired = true;
    return;
  }
  let session;
  try {
    session = await openSession();
    await fc.asyncModelRun(() => ({model: {}, real: session}), commands);
    await session.context.tracing.stop();
    await session.context.close();
  } catch (error) {
    const failed = session ?? error.session;
    lastFailure = {message: error.message, steps: [...(failed?.steps ?? [])], specs: [...(failed?.specs ?? [])]};
    if (failed) {
      await failed.context.tracing.stop({path: path.join(results, 'trace.zip')}).catch(() => {});
      await failed.context.close().catch(() => {});
    }
    throw error;
  }
});

// One path, from the specs a failed run printed.
async function replay(specs) {
  let session;
  try {
    session = await openSession();
    await fc.asyncModelRun(() => ({model: {}, real: session}), specs.map(build));
    await session.context.close();
    return undefined;
  } catch (error) {
    const failed = session ?? error.session;
    await failed?.context.tracing.stop({path: path.join(results, 'trace.zip')}).catch(() => {});
    await failed?.context.close().catch(() => {});
    return {message: error.message, steps: [...(failed?.steps ?? [])], specs: [...(failed?.specs ?? [])]};
  }
}

let failure;
let paths = 0;
if (replaySpecs) {
  failure = await replay(replaySpecs);
  paths = 1;
} else {
  let details;
  const keepDetails = () => ({onAllRunsComplete: (d) => { details = d; }});
  await fc.assert(property, {seed, numRuns: 20_000, plugins: [keepDetails]}).catch(() => {});
  paths = details?.numRuns ?? 0;
  failure = details?.failed ? lastFailure ?? {message: details.errorInstance?.message ?? 'the run failed', steps: [], specs: []} : undefined;
}
await browser.close();

if (!failure) {
  const how = replaySpecs ? 'the replayed path did not fail' : `${paths} paths, none failed`;
  console.log(`explore: ${how} (seed ${seed}${expired ? `, stopped after ${minutes} minutes` : ''})`);
  process.exit(0);
}

const relative = path.relative(process.cwd(), path.join(here, '..')) || '.';
const replayCommand = [
  `EXPLORE_BASE_URL=${baseUrl}`,
  statePath ? `EXPLORE_STATE=${statePath}` : '',
  `EXPLORE_SEED=${seed}`,
  `EXPLORE_REPLAY='${JSON.stringify(failure.specs)}'`,
  `npm --prefix ${relative} run random-user`,
].filter(Boolean).join(' ');
const report = [
  `EXPLORE FAILED: ${failure.message}`,
  `seed: ${seed}`,
  `path: ${JSON.stringify(failure.specs)}`,
  'steps:',
  ...failure.steps.map((step, i) => `  ${i + 1}. ${step}`),
  'replay:',
  `  ${replayCommand}`,
  `trace: ${path.join(results, 'trace.zip')}`,
].join('\n');
console.log(report);
fs.writeFileSync(path.join(results, 'failure.txt'), `${report}\n`);
if (process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, `### Random user failed\n\n\`\`\`\n${report}\n\`\`\`\n`);
process.exit(1);
