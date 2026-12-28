// The controls a person could use right now: visible, enabled and not covered, named by the role
// a screen reader gives them. One read of the page per call, so a step sees what the last step
// left, and a read costs milliseconds where one query per role costs seconds.

// Runs inside the page. Returns the elements of one kind, in document order, as an array.
function collect({kind, origin, leavesSession}) {
  const implicitRole = (el) => {
    const explicit = el.getAttribute('role');
    if (explicit) return explicit;
    const tag = el.tagName.toLowerCase();
    if (tag === 'button' || tag === 'summary') return 'button';
    if (tag === 'a') return 'link';
    if (tag === 'select') return 'combobox';
    if (tag === 'input') {
      const type = (el.getAttribute('type') || 'text').toLowerCase();
      if (['button', 'submit', 'reset', 'image'].includes(type)) return 'button';
      if (type === 'checkbox' || type === 'radio') return type;
    }
    return null;
  };
  const visible = (el) => {
    const rect = el.getBoundingClientRect();
    if (rect.width === 0 || rect.height === 0) return false;
    const style = getComputedStyle(el);
    if (style.visibility === 'hidden' || style.display === 'none' || style.pointerEvents === 'none') return false;
    return !el.closest('[inert], [aria-hidden="true"]');
  };
  const enabled = (el) => !el.matches(':disabled') && el.getAttribute('aria-disabled') !== 'true';
  const nameOf = (el) =>
    (el.getAttribute('aria-label') || el.innerText || el.getAttribute('title') || el.value || el.getAttribute('placeholder') || el.getAttribute('name') || '')
      .replace(/\s+/g, ' ').trim().slice(0, 40);

  if (kind === 'field') {
    const selector = 'input:not([type=hidden]):not([type=checkbox]):not([type=radio]):not([type=submit]):not([type=button]):not([type=file]):not([type=image]):not([type=reset]), textarea, [contenteditable=""], [contenteditable="true"]';
    return [...document.querySelectorAll(selector)].filter((el) => visible(el) && enabled(el) && !el.readOnly)
      .map((el) => ({el, label: `field "${nameOf(el)}" (${el.getAttribute('type') || 'text'})`, type: el.getAttribute('type') || 'text'}));
  }
  const selector = 'button, summary, a[href], select, input[type=checkbox], input[type=radio], input[type=submit], input[type=button], input[type=reset], [role=button], [role=link], [role=tab], [role=switch], [role=menuitem], [role=option], [role=checkbox], [role=radio], [role=combobox]';
  const found = [];
  for (const el of document.querySelectorAll(selector)) {
    const role = implicitRole(el);
    if (!role || !visible(el) || !enabled(el)) continue;
    const name = nameOf(el);
    if (new RegExp(leavesSession, 'i').test(name)) continue;
    if (role === 'link' && el.href && new URL(el.href, location.href).origin !== origin) continue;
    // Only what a pointer would reach: the control, or something inside it, is on top at its centre.
    const rect = el.getBoundingClientRect();
    const x = Math.min(Math.max(rect.left + rect.width / 2, 0), innerWidth - 1);
    const y = Math.min(Math.max(rect.top + rect.height / 2, 0), innerHeight - 1);
    const top = document.elementFromPoint(x, y);
    const offscreen = rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth;
    if (!offscreen && top && !el.contains(top) && !top.contains(el)) continue;
    found.push({el, label: `${role} "${name}"`});
  }
  return found;
}

// A random click that signs the test user out ends the session for every later step.
const LEAVES_SESSION = 'sign[- ]?out|log[- ]?out';

async function read(page, kind, origin) {
  const list = await page.evaluateHandle(collect, {kind, origin, leavesSession: LEAVES_SESSION});
  const described = await list.evaluate((items) => items.map(({el, ...rest}) => rest));
  const at = async (index) => {
    const handle = await list.evaluateHandle((items, i) => items[i].el, index);
    return handle.asElement();
  };
  return {described, at, dispose: () => list.dispose().catch(() => {})};
}

export const clickable = (page, origin) => read(page, 'control', origin);
export const fields = (page, origin) => read(page, 'field', origin);
