// The Lighthouse driver of lighthouse.yml (REPO-STANDARD.md U4): three Lighthouse CI runs per page in
// its default mobile configuration, the median of each reading judged against U4's targets and the
// caller's floors in lighthouserc.json, and the table written to the job summary.
//
//   A target missed with no floor        a warning, with the floor to commit at today's number.
//   A floor missed                       a failure.
//   A floor lower than the base branch's a failure: a floor only rises.
//
// Environment: LIGHTHOUSE_BASE_URL, LIGHTHOUSE_PAGES (one path per line), LIGHTHOUSE_NOINDEX_PAGES
// (pages that answer noindex, where SEO is not read), LIGHTHOUSE_RC (the caller's lighthouserc.json,
// default ./lighthouserc.json), LIGHTHOUSE_BASE_RC (the base branch's copy, when there is one),
// LIGHTHOUSE_RESULTS (the folder for the raw reports), LIGHTHOUSE_RUNS (default 3).
import {spawnSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

// score: a category score out of 100, at least the target; ms and cls: at most the target.
const MEASURES = [
  {key: 'performance', label: 'Performance', unit: 'score', target: 90, read: (l) => l.categories.performance.score * 100},
  {key: 'accessibility', label: 'Accessibility', unit: 'score', target: 95, read: (l) => l.categories.accessibility.score * 100},
  {key: 'best-practices', label: 'Best practices', unit: 'score', target: 95, read: (l) => l.categories['best-practices'].score * 100},
  {key: 'seo', label: 'SEO', unit: 'score', target: 90, read: (l) => l.categories.seo.score * 100},
  {key: 'lcp', label: 'LCP', unit: 'ms', target: 2500, read: (l) => l.audits['largest-contentful-paint'].numericValue},
  {key: 'cls', label: 'CLS', unit: '', target: 0.1, read: (l) => l.audits['cumulative-layout-shift'].numericValue},
  {key: 'tbt', label: 'TBT', unit: 'ms', target: 200, read: (l) => l.audits['total-blocking-time'].numericValue},
];
const byKey = Object.fromEntries(MEASURES.map((m) => [m.key, m]));
const higherIsBetter = (m) => m.unit === 'score';
const meets = (m, value, limit) => (higherIsBetter(m) ? value >= limit : value <= limit);
const median = (values) => {
  const sorted = [...values].sort((a, b) => a - b);
  const mid = sorted.length >> 1;
  return sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
};
const show = (m, v) => (m.unit === 'ms' ? `${Math.round(v)} ms` : m.key === 'cls' ? v.toFixed(3) : String(Math.round(v)));
// The floor written for a reading: scores round down and times and CLS round up, so today's own
// median never fails its own floor.
const floorFor = (m, v) => (m.unit === 'score' ? Math.floor(v) : m.key === 'cls' ? Math.ceil(v * 1000) / 1000 : Math.ceil(v));

const env = process.env;
const fail = (message) => { console.error(`::error title=U4::${message}`); process.exit(1); };
const lines = (value) => (value ?? '').split('\n').map((l) => l.trim()).filter(Boolean);
const baseUrl = (env.LIGHTHOUSE_BASE_URL ?? '').replace(/\/$/, '');
const pages = lines(env.LIGHTHOUSE_PAGES);
const noindex = new Set(lines(env.LIGHTHOUSE_NOINDEX_PAGES));
const runs = Number(env.LIGHTHOUSE_RUNS ?? 3);
if (!baseUrl || pages.length === 0) fail('lighthouse.yml needs a base-url and at least one page');
for (const page of [...pages, ...noindex]) if (!page.startsWith('/')) fail(`the page ${page} is not a path starting with /`);
for (const page of noindex) if (!pages.includes(page)) fail(`noindex-pages lists ${page}, which pages does not`);

const readFloors = (file) => {
  if (!file || !fs.existsSync(file)) return {};
  let parsed;
  try { parsed = JSON.parse(fs.readFileSync(file, 'utf8')); } catch (e) { fail(`${file} is not valid JSON: ${e.message}`); }
  const floors = parsed.floors ?? {};
  for (const [page, readings] of Object.entries(floors)) {
    for (const [key, value] of Object.entries(readings)) {
      if (!byKey[key] || typeof value !== 'number') fail(`${file}: the floor ${page} ${key} is not one of ${Object.keys(byKey).join(', ')} with a number`);
    }
  }
  return floors;
};
const floors = readFloors(env.LIGHTHOUSE_RC ?? 'lighthouserc.json');
const baseFloors = readFloors(env.LIGHTHOUSE_BASE_RC);

const failures = [];
const warnings = [];
// A floor only rises: every floor the base branch has stays, at its value or stricter.
for (const [page, readings] of Object.entries(baseFloors)) {
  for (const [key, was] of Object.entries(readings)) {
    const now = floors[page]?.[key];
    if (now === undefined) continue; // dropped: allowed only while the page meets the target, judged below
    if (!meets(byKey[key], now, was)) failures.push(`the floor ${page} ${byKey[key].label} went from ${was} to ${now}; a floor only rises`);
  }
}

const results = path.resolve(env.LIGHTHOUSE_RESULTS ?? 'lighthouse-results');
fs.rmSync(results, {recursive: true, force: true});
fs.mkdirSync(results, {recursive: true});
const here = path.dirname(fileURLToPath(import.meta.url));
const lhci = path.join(here, 'node_modules', '.bin', 'lhci');
const collect = spawnSync(lhci, ['collect', ...pages.flatMap((p) => ['--url', baseUrl + p]), '--numberOfRuns', String(runs), '--settings.chromeFlags=--no-sandbox'], {cwd: results, stdio: 'inherit'});
if (collect.status !== 0) fail('Lighthouse CI could not collect the pages');

const reports = fs.readdirSync(path.join(results, '.lighthouseci')).filter((f) => /^lhr-.*\.json$/.test(f)).map((f) => JSON.parse(fs.readFileSync(path.join(results, '.lighthouseci', f), 'utf8')));
const table = [];
for (const page of pages) {
  const mine = reports.filter((r) => new URL(r.requestedUrl).pathname + new URL(r.requestedUrl).search === page);
  if (mine.length !== runs) fail(`${page}: expected ${runs} reports, found ${mine.length}`);
  for (const r of mine) {
    if (r.configSettings.formFactor !== 'mobile') fail(`${page}: Lighthouse ran in ${r.configSettings.formFactor}, not mobile`);
    if (r.runtimeError) fail(`${page}: Lighthouse stopped with ${r.runtimeError.code}: ${r.runtimeError.message}`);
  }
  const wanted = MEASURES.filter((m) => !(m.key === 'seo' && noindex.has(page)));
  const row = {page, cells: []};
  const suggested = {};
  for (const m of wanted) {
    const value = median(mine.map((r) => m.read(r)));
    const floor = floors[page]?.[m.key];
    let status = 'meets the target';
    if (floor !== undefined && !meets(m, value, floor)) {
      status = `below its floor ${show(m, floor)}`;
      failures.push(`${page} ${m.label} is ${show(m, value)}, below its floor ${show(m, floor)}`);
    } else if (!meets(m, value, m.target)) {
      if (floor !== undefined) {
        status = `holds its floor ${show(m, floor)}`;
      } else {
        status = 'below the target, no floor';
        suggested[m.key] = floorFor(m, value);
        warnings.push(`${page} ${m.label} is ${show(m, value)}, short of the target ${show(m, m.target)}; commit its floor at today's number in lighthouserc.json`);
      }
    } else if (floor === undefined && baseFloors[page]?.[m.key] !== undefined) {
      status = 'meets the target, its floor was dropped';
    }
    row.cells.push({m, value, status});
  }
  row.suggested = suggested;
  table.push(row);
}

const out = ['## Page scores (U4)', '', `Lighthouse CI ${runs} runs per page, mobile, the median of each reading.`, '', '| Page | Reading | Median | Target | Floor | Result |', '| --- | --- | --- | --- | --- | --- |'];
for (const {page, cells} of table) {
  for (const {m, value, status} of cells) {
    const floor = floors[page]?.[m.key];
    out.push(`| \`${page}\` | ${m.label} | ${show(m, value)} | ${higherIsBetter(m) ? '≥' : '≤'} ${show(m, m.target)} | ${floor === undefined ? '' : show(m, floor)} | ${status} |`);
  }
}
const suggestions = Object.fromEntries(table.filter((r) => Object.keys(r.suggested).length).map((r) => [r.page, {...(floors[r.page] ?? {}), ...r.suggested}]));
if (Object.keys(suggestions).length) {
  out.push('', 'A page below a target keeps a floor at today\'s number. Add to `lighthouserc.json`:', '', '```json', JSON.stringify({floors: {...floors, ...suggestions}}, null, 2), '```');
}
const text = out.join('\n');
console.log(text);
if (env.GITHUB_STEP_SUMMARY) fs.appendFileSync(env.GITHUB_STEP_SUMMARY, `${text}\n`);

for (const w of warnings) console.log(`::warning title=U4 (new)::${w}`);
for (const f of failures) console.log(`::error title=U4::${f}`);
process.exit(failures.length ? 1 : 0);
