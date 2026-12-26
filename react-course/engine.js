// Compiles what was typed, runs it in real React, and checks it by using it.
// window.ENGINE = { load(code, clock), mount(Comp, host), check(step, code), realClock }
{
const { createRoot, flushSync } = ReactDOM;
const pause = () => new Promise(done => { const c = new MessageChannel(); c.port1.onmessage = done; c.port2.postMessage(0); });

// ---- compiling ----
// A loop that never ends would freeze the page, so every loop counts its turns.
const guard = ({ types: t, template }) => {
  const tick = template(`if (++COUNT > 200000) throw new Error('A loop on line LINE never ends. I stopped it after 200,000 turns.');`.replace('LINE', '%%line%%'), { syntacticPlaceholders: false, placeholderPattern: /^COUNT$/ });
  return { visitor: { Loop(path) {
    if (path.node.guarded) return; path.node.guarded = true;
    const id = path.scope.generateUidIdentifier('turns'), line = path.node.loc?.start.line ?? '?';
    const test = tick({ COUNT: id }); test.consequent.argument.arguments[0].value = test.consequent.argument.arguments[0].value.replace('%%line%%', line);
    path.ensureBlock(); path.get('body').unshiftContainer('body', test);
    path.insertBefore(t.variableDeclaration('let', [t.variableDeclarator(id, t.numericLiteral(0))]));
  } } };
};
let runs = 0;
window.__made = {};

// `clock` stands in for the browser's timers, so a test can move time by hand.
function load(code, clock, say = () => {}) {
  let out;
  try {
    out = Babel.transform(code, { filename: 'your-code.jsx', ast: true, retainLines: true, sourceType: 'module', presets: [['react', { runtime: 'classic' }]], plugins: [guard, 'transform-modules-commonjs'] });
  } catch (e) {
    const err = new Error(e.message.replace(/^.*?your-code\.jsx: /, '').replace(/\s*\(\d+:\d+\)/, '')); err.line = e.loc?.line; throw err;
  }
  const ast = Babel.transform(code, { filename: 'your-code.jsx', ast: true, code: false, sourceType: 'module', parserOpts: { plugins: ['jsx'] } }).ast;
  const id = 'r' + ++runs, names = ['exports', 'require', 'React', 'console', ...Object.keys(clock)];
  // A script tag rather than eval, which the page's security policy may refuse. "<\/script" can't end it early.
  const tag = document.createElement('script');
  tag.textContent = `window.__made.${id}=function(${names.join()}){${out.code.replace(/<\/(script)/gi, '<\\/$1')}\n};\n//# sourceURL=your-code-${id}.js`;
  document.head.append(tag); tag.remove();
  const make = window.__made[id]; delete window.__made[id];
  if (!make) throw new Error('The browser couldn’t read this code.');
  const exports = {};
  const need = name => { if (name === 'react') return React; throw new Error(`There is no '${name}' here. Only 'react' can be imported on this page.`); };
  const log = kind => (...a) => say(kind, a.map(v => typeof v === 'string' ? v : show(v)).join(' '));
  make(exports, need, React, { log: log('log'), info: log('log'), warn: log('warn'), error: log('error') }, ...Object.values(clock));
  if (typeof exports.default !== 'function') throw new Error(code.trim() ? 'Nothing here is marked export default, so I don’t know which component to show.' : 'There is no code yet.');
  return { Comp: exports.default, ast };
}
const show = v => { try { return typeof v === 'object' ? JSON.stringify(v) : String(v); } catch { return String(v); } };
const lineOf = e => { if (e?.line) return e.line; const m = /your-code-r\d+\.js:(\d+)/.exec(e?.stack || ''); return m ? Number(m[1]) : null; };
function explain(e) {
  const line = lineOf(e), text = String(e?.message ?? e);
  let more = '';
  const m = /^(\w+) is not defined/.exec(text) || /Can't find variable: (\w+)/.exec(text);
  if (m) more = `\nThere is nothing called ${m[1]}. Check the spelling and the capitals${/^use[A-Z]/.test(m[1]) ? ', and that it is in the import line' : ''}.`;
  else if (/Too many re-renders/.test(text)) more = '\nA setter is probably being called during the render. onClick needs a function: () => setX(…), not setX(…).';
  return (line ? `Line ${line}: ` : '') + text + more;
}

// ---- running ----
function mount(Comp, host, fail) {
  const root = createRoot(host, { onUncaughtError: fail, onCaughtError: fail });
  try { flushSync(() => root.render(React.createElement(Comp))); } catch (e) { fail(e); }
  let gone = false;
  return () => { if (!gone) { gone = true; flushSync(() => root.unmount()); } };
}
const realClock = Object.fromEntries(['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'requestAnimationFrame', 'cancelAnimationFrame'].map(n => [n, (...a) => window[n](...a)]));

function handClock() {
  let now = 0, id = 0; const jobs = new Map();
  const add = (run, wait, every) => (jobs.set(++id, { run, at: now + Math.max(1, wait || 0), every: every && Math.max(1, wait || 0) }), id), drop = n => { jobs.delete(n); };
  const api = { setTimeout: (f, ms, ...a) => add(() => f(...a), ms), clearTimeout: drop, setInterval: (f, ms, ...a) => add(() => f(...a), ms, true), clearInterval: drop, requestAnimationFrame: f => add(() => f(now), 1000 / 60), cancelAnimationFrame: drop };
  return { api, pending: () => jobs.size, async wait(ms) {
    const end = now + ms;
    for (;;) {
      let next = null;
      for (const [k, j] of jobs) if (j.at <= end + 1e-6 && (!next || j.at < next[1].at)) next = [k, j];
      if (!next) break;
      const [k, j] = next; now = j.at;
      if (j.every) j.at += j.every; else jobs.delete(k);
      flushSync(j.run); await pause();
    }
    now = end;
  } };
}

// Every check gets a fresh copy of the component, so no check depends on the one before it.
async function trial(code, run) {
  const clock = handClock(), host = document.createElement('div'); host.id = 'stage'; host.className = 'screen'; host.setAttribute('aria-hidden', 'true'); document.body.append(host);
  let broke = null, stop = () => {};
  const fail = e => { broke ??= e; };
  const heard = e => { fail(e.error ?? new Error(e.message)); e.preventDefault(); };
  window.addEventListener('error', heard);
  const quiet = console.error; console.error = () => {};
  const well = () => { if (broke) throw new Error('It stopped with an error. ' + explain(broke)); };
  const settle = async () => { await pause(); await pause(); well(); };
  try {
    const { Comp, ast } = load(code, clock.api);
    stop = mount(Comp, host, fail); await settle();
    const q = sel => { const el = host.querySelector(sel); if (!el) throw new Error(`There is no <${sel}> on the screen.`); return el; };
    await run({
      q, all: sel => [...host.querySelectorAll(sel)], text: () => host.textContent.trim(), pending: clock.pending, unmount: () => stop(),
      async click(sel) { q(sel).click(); await settle(); },
      async type(sel, value) { const el = q(sel); Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, value); el.dispatchEvent(new Event('input', { bubbles: true })); await settle(); },
      async move(sel, percent) { const el = q(sel), r = el.getBoundingClientRect(); el.dispatchEvent(new PointerEvent('pointermove', { bubbles: true, clientX: r.left + r.width * percent / 100, clientY: r.top + 5 })); await settle(); },
      async wait(ms) { await clock.wait(ms); await settle(); },
      async frames(n) { await clock.wait(n * 1000 / 60 + .01); await settle(); },
      keyOf: el => { const k = Object.keys(el).find(k => k.startsWith('__reactFiber$')); let f = el[k]; return f?.key ?? null; },
      find(type, ok = () => true) { const got = []; (function walk(n) { if (!n || typeof n !== 'object') return; if (Array.isArray(n)) return n.forEach(walk); if (n.type === type && ok(n)) got.push(n); for (const k in n) if (k !== 'loc' && !/omments$/.test(k)) walk(n[k]); })(ast.program); return got; },
    });
    well();
  } finally { try { stop(); } catch {} await pause(); window.removeEventListener('error', heard); console.error = quiet; host.remove(); }
}
async function check(step, code) {
  const out = [];
  for (const [say, run] of step.checks) try { await trial(code, run); out.push({ say, ok: true }); } catch (e) { out.push({ say, ok: false, why: e.line ? explain(e) : e.message }); }
  return out;
}
window.ENGINE = { load, mount, check, explain, realClock };
}
