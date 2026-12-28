// The load step of explore.yml: a constant arrival rate of 20 requests per second for 60 seconds
// on the read routes the caller lists (REPO-STANDARD.md S6). It fails when the 95th percentile of
// the response time passes 500 ms or more than 0.5% of the answers are 5xx, and prints the
// requests per second it reached.
//
// Environment: EXPLORE_BASE_URL, EXPLORE_READ_ROUTES (one path per line), EXPLORE_TOKEN_FILE (a
// bearer token, when the stack signs a test user in), EXPLORE_RESULTS (the folder that takes
// load-summary.md), EXPLORE_LOAD_SECONDS (60; only the self-test shortens it).
import http from 'k6/http';
import exec from 'k6/execution';
import {Rate} from 'k6/metrics';

const RATE = 20;
const SECONDS = Number(__ENV.EXPLORE_LOAD_SECONDS || 60);
const base = (__ENV.EXPLORE_BASE_URL || '').replace(/\/$/, '');
const routes = (__ENV.EXPLORE_READ_ROUTES || '').split('\n').map((r) => r.trim()).filter(Boolean);
const token = __ENV.EXPLORE_TOKEN_FILE ? open(__ENV.EXPLORE_TOKEN_FILE).trim() : '';
const serverErrors = new Rate('server_errors');

export const options = {
  scenarios: {
    read_routes: {
      executor: 'constant-arrival-rate',
      rate: RATE,
      timeUnit: '1s',
      duration: `${SECONDS}s`,
      // A slow route holds each request for its whole answer, so the pool must cover the rate
      // times the longest answer a run may tolerate before it fails on its p95.
      preAllocatedVUs: 20,
      maxVUs: 200,
    },
  },
  thresholds: {
    http_req_duration: ['p(95)<=500'],
    server_errors: ['rate<=0.005'],
  },
};

export function setup() {
  if (!base || routes.length === 0) throw new Error('explore.yml needs a base-url and at least one read route');
}

export default function () {
  const route = routes[exec.scenario.iterationInInstance % routes.length];
  const res = http.get(base + route, {headers: token ? {Authorization: `Bearer ${token}`} : {}});
  serverErrors.add(res.status >= 500);
}

export function handleSummary(data) {
  const reached = data.metrics.http_reqs.values.rate;
  const p95 = data.metrics.http_req_duration.values['p(95)'];
  const errors = data.metrics.server_errors ? data.metrics.server_errors.values.rate : 0;
  const passed = (m) => Object.values((data.metrics[m] || {}).thresholds || {}).every((t) => t.ok);
  const lines = [
    `load: reached ${reached.toFixed(1)} requests per second (target ${RATE}) over ${SECONDS} s on ${routes.join(', ')}`,
    `load: p95 ${p95.toFixed(0)} ms (limit 500 ms) ${passed('http_req_duration') ? 'ok' : 'FAILED'}`,
    `load: 5xx ${(errors * 100).toFixed(2)}% of answers (limit 0.5%) ${passed('server_errors') ? 'ok' : 'FAILED'}`,
  ];
  const out = {stdout: `${lines.join('\n')}\n`};
  // The workflow appends this file to the job summary; k6 would overwrite the summary itself.
  if (__ENV.EXPLORE_RESULTS) {
    const rows = ['## Read-route load (S6)', '', ...lines.map((l) => `- ${l.replace(/^load: /, '')}`)];
    out[`${__ENV.EXPLORE_RESULTS}/load-summary.md`] = `${rows.join('\n')}\n`;
  }
  return out;
}
