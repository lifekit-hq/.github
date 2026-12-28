import * as fc from 'fast-check';
import {clickable, fields} from './controls.mjs';
import {textValue, numberValue, dateValue} from './values.mjs';
import {verdict} from './page-health.mjs';

export const PHONE = {width: 390, height: 844};
export const DESKTOP = {width: 1280, height: 800};
const ACTION_TIMEOUT = 2000;

// A command is one thing a person does, kept as a plain spec ({kind, ...}) so a failing path can be
// printed as JSON and replayed without fast-check: its own replay path for commands depends on
// which commands ran, so it cannot rebuild a shrunk path from a seed. A command names what it did
// in session.steps before doing it, so a failure prints the resolved control ("click button
// \"Save\""), not an index. After the action it applies the verdict; a step that cannot act
// because the page moved on is not a failure.
export function build(spec) {
  return {
    spec,
    check: () => true,
    toString: () => JSON.stringify(spec),
    async run(_model, session) {
      session.specs.push(spec);
      const outcome = await actions[spec.kind](spec, session);
      if (outcome === 'skipped') return;
      const problem = await verdict(session.page, session.problems);
      if (problem) throw new Error(problem);
    },
  };
}

async function attempt(session, label, action) {
  session.steps.push(label);
  try {
    await action();
  } catch (error) {
    if (error?.name !== 'TimeoutError' && !/detached|not attached|intercepts pointer/i.test(String(error?.message))) throw error;
    session.steps[session.steps.length - 1] = `${label} (the page had moved on)`;
    return 'skipped';
  }
}

const click = async ({pick}, session) => {
  const controls = await clickable(session.page, session.origin);
  try {
    if (controls.described.length === 0) return skipStep(session, 'click: no usable control');
    const index = pick % controls.described.length;
    const target = await controls.at(index);
    return await attempt(session, `click ${controls.described[index].label}`, () => target.click({timeout: ACTION_TIMEOUT}));
  } finally {
    controls.dispose();
  }
};

const type = async ({pick, text, number, date}, session) => {
  const found = await fields(session.page, session.origin);
  try {
    if (found.described.length === 0) return skipStep(session, 'type: no usable field');
    const index = pick % found.described.length;
    const {label, type: kind} = found.described[index];
    const value = kind === 'number' || kind === 'range' ? number : /date|month|week/.test(kind) ? date : text;
    const shown = value.length > 30 ? `${JSON.stringify(value.slice(0, 30))}... (${value.length} characters)` : JSON.stringify(value);
    const target = await found.at(index);
    return await attempt(session, `type ${shown} into ${label}`, () => target.fill(value, {timeout: ACTION_TIMEOUT}));
  } finally {
    found.dispose();
  }
};

const back = (_spec, session) => attempt(session, 'go back', () => session.page.goBack({timeout: ACTION_TIMEOUT}));
const reload = (_spec, session) => attempt(session, 'reload', () => session.page.reload({timeout: 10000}));
const resize = ({phone}, session) =>
  attempt(session, phone ? 'switch to phone size' : 'switch to desktop size', () => session.page.setViewportSize(phone ? PHONE : DESKTOP));

const actions = {click, type, back, reload, resize};

function skipStep(session, label) {
  session.steps.push(`${label} (nothing to act on)`);
  return 'skipped';
}

const pick = fc.nat(999);

// Clicks weigh most, as they do in use; the rest keep the odds of a typed value, a reload or a
// size switch between two clicks high enough for a short path to cross them.
export const anyCommand = fc.oneof(
  {weight: 8, arbitrary: pick.map((p) => build({kind: 'click', pick: p}))},
  {weight: 4, arbitrary: fc.record({pick, text: textValue, number: numberValue, date: dateValue}).map((v) => build({kind: 'type', ...v}))},
  {weight: 1, arbitrary: fc.constant(build({kind: 'back'}))},
  {weight: 1, arbitrary: fc.constant(build({kind: 'reload'}))},
  {weight: 1, arbitrary: fc.boolean().map((phone) => build({kind: 'resize', phone}))},
);
