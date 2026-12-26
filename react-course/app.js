// The page: the first screen, the lesson view, the editor, and saving.
{
const $ = id => document.getElementById(id), { load, mount, check, explain, realClock } = ENGINE;
const own = { id: 'own', title: 'Your own', own: true, code: '', notes: [], checks: [],
  idea: `<p>A blank page with real React behind it. Nothing is checked. Build something small and strange, and bring it to the chat.</p>` };
const all = [...STEPS, own], esc = s => s.replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' })[c]);

// ---- colouring code ----
const words = /^(import|from|export|default|function|return|const|let|var|if|else|for|while|of|in|new|throw|try|catch|typeof|async|await|true|false|null|undefined)$/;
function paint(src) {
  let depth = 0, out = '', last = '';
  const re = /(\/\/.*|\/\*[\s\S]*?\*\/)|('(?:\\.|[^'\\\n])*'?|"(?:\\.|[^"\\\n])*"?|`(?:\\.|[^`\\])*`?)|(<\/?)([A-Za-z][\w.]*)|(\d+(?:\.\d+)?)|([A-Za-z_$][\w$]*)|([()[\]{}])|(=>|&&|\|\||===|!==|\.\.\.|[=+\-*/%<>!?:])|([\s\S])/g;
  for (const m of src.matchAll(re)) {
    const [x, com, str, open, tag, num, word, br, op] = m, after = src.slice(m.index + x.length);
    const s = (c, v) => `<span class="${c}">${esc(v)}</span>`;
    // an apostrophe in plain text on the page (don't) is not the start of a string
    if (com) out += s('c', com); else if (str) out += s('s', str);
    else if (tag) out += esc(open) + s('t', tag);
    else if (num) out += s('n', num);
    else if (word) out += words.test(word) ? s('k', word) : /^\(/.test(after) ? s('f', word) : /^=[{"]/.test(after) ? s('a', word) : esc(word);
    else if (br) { if (/[)\]}]/.test(br)) depth = Math.max(0, depth - 1); out += s('b' + depth % 3, br); if (/[([{]/.test(br)) depth++; }
    else out += op && !(op === '>' && /\S/.test(last)) && !(op === '/' && after[0] === '>') ? s('k', op) : esc(x);
    last = x;
  }
  return out;
}
// Colour the whole text, then cut it into lines, closing and reopening any span that crosses a line end.
function lines(src) { let open = ''; return paint(src).split('\n').map(l => { const start = open; for (const m of l.matchAll(/<span class="\w+">|<\/span>/g)) open = m[0] === '</span>' ? '' : m[0]; return start + l + (open ? '</span>' : ''); }); }
const inline = html => html.replace(/<code>(.*?)<\/code>/g, (_, c) => { const d = document.createElement('i'); d.innerHTML = c; return `<code>${paint(d.textContent)}</code>`; });

// ---- what has been typed ----
const KEY = 'react-course-1';
let work = {}, db = null, now = null, stop = () => {}, turn = 0;
try { work = JSON.parse(localStorage.getItem(KEY)) || {}; } catch {}
const mine = id => work[id] ??= { code: '', passed: false, good: '', at: 0, last: '' };
const note = s => { $('saved').textContent = s; };
const waiting = new Set(); let sending = false, timer = 0;
function keep(id, change) {
  Object.assign(mine(id), change, { at: Date.now() });
  try { localStorage.setItem(KEY, JSON.stringify(work)); } catch {}
  waiting.add(id); clearTimeout(timer); timer = setTimeout(send, 1200);
}
async function send() {
  if (!db || sending) return; sending = true;
  while (waiting.size) {
    const id = [...waiting][0]; waiting.delete(id);
    try { await db.doc('work/' + id).set({ ...work[id] }); note('Saved. Claude can read it in our chat.'); }
    catch { waiting.add(id); note('Saved in this browser only.'); break; }
  }
  sending = false;
}
async function connect() {
  let store = null; try { store = await window.claude?.use?.('db'); } catch {}
  if (!store) return;
  try {
    const snap = await store.collection('work').get();
    for (const d of snap.docs) { const theirs = d.data(); if (all.some(s => s.id === d.id) && theirs.at > (work[d.id]?.at || 0)) {
      work[d.id] = { ...theirs };
      if (now?.id === d.id && $('code').value !== theirs.code) { $('code').value = theirs.code; redraw(); }
    } else if (work[d.id]?.at > theirs.at) waiting.add(d.id); }
    const held = new Set(snap.docs.map(d => d.id)); for (const id in work) if (work[id].at && !held.has(id)) waiting.add(id);
  } catch { return; }
  db = store; $('reads').textContent = 'Your code is saved as you go, and Claude can read it in our chat when you want to walk through it.'; menu(); send();
}

// ---- the menu ----
function menu() {
  $('nav').innerHTML = all.map((s, i) => `<a href="#${s.id}" class="${work[s.id]?.passed ? 'done' : ''}" ${now === s ? 'aria-current="page"' : ''} aria-label="${i + 1}. ${esc(s.title)}${work[s.id]?.passed ? ', done' : ''}"><i>${work[s.id]?.passed ? '✓' : i + 1}</i><span>${esc(s.title)}</span></a>`).join('');
  const on = $('nav').querySelector('[aria-current]'); if (on) $('nav').scrollLeft = on.offsetLeft - $('nav').clientWidth / 2;
  const next = STEPS.find(s => !work[s.id]?.passed) || own; $('begin').href = '#' + next.id; $('begin').textContent = Object.values(work).some(w => w.code || w.passed) ? 'Carry on' : 'Start';
}

// ---- a lesson ----
function go() {
  const step = all.find(s => '#' + s.id === location.hash) || null;
  if (step && step === now) return;
  halt(); now = step; $('start-view').hidden = !!step; $('step-view').hidden = !step; menu();
  document.title = 'React()'; scrollTo(0, 0); if (!step) return;
  const i = all.indexOf(step), rows = lines(step.code), text = step.code.split('\n');
  const at = step.notes.map(([piece]) => text.findIndex(l => l.includes(piece)));
  $('title').textContent = step.title; $('idea').innerHTML = inline(step.idea);
  for (const c of ['.listing', '.notes', '.after']) document.querySelector(c).hidden = !!step.own;
  $('listing').innerHTML = rows.map((l, n) => `<div data-n="${n + 1}" class="${at.includes(n) ? 'noted' : ''}"><span class="l">${l || ' '}</span></div>`).join('');
  $('notes').innerHTML = step.notes.map(([piece, say], n) => `<li data-line="${at[n]}"><button><em>${at[n] + 1}</em>${paint(text[at[n]].trim())}</button>${inline(say)}</li>`).join('');
  $('try').innerHTML = inline(step.try || ''); $('read').href = 'https://react.dev/' + step.read;
  $('own').innerHTML = step.own ? `<h2>Starting a real project on your Mac</h2><p>A web app, with <a href="https://react.dev/learn/build-a-react-app-from-scratch">Vite</a>:</p><pre class="code">npm create vite@latest my-app -- --template react</pre><p style="margin-top:18px">A film, with <a href="https://www.remotion.dev/docs/">Remotion</a>:</p><pre class="code">npx create-video@latest</pre>` : '';
  const m = mine(step.id); let begun = '';
  if (!m.code && step.from && work[step.from]?.good) { m.code = work[step.from].good; begun = `This starts with your own code from lesson ${all.findIndex(s => s.id === step.from) + 1}. Change it to match.`; }
  $('code').value = m.code; $('again').textContent = 'Start over'; $('verdict').textContent = begun; $('checks').innerHTML = step.checks.map(([s]) => `<li><i>·</i><span>${esc(s)}</span></li>`).join('');
  $('next').hidden = !m.passed || step.own; $('next').href = '#' + (all[i + 1]?.id || 'start'); $('next').textContent = 'Next: ' + (all[i + 1]?.title || '');
  redraw();
}
const light = n => { for (const el of document.querySelectorAll('#listing div,#notes li')) el.classList.toggle('lit', n >= 0 && (Number(el.dataset.line ?? el.dataset.n - 1) === n)); };
$('notes').addEventListener('pointerover', e => { const li = e.target.closest('li'); if (li) light(Number(li.dataset.line)); });
$('notes').addEventListener('click', e => { const li = e.target.closest('li'); if (li) light(Number(li.dataset.line)); });
$('notes').addEventListener('focusin', e => light(Number(e.target.closest('li').dataset.line)));
$('listing').addEventListener('click', e => { const d = e.target.closest('.noted'); if (!d) return; const n = d.dataset.n - 1; light(n); document.querySelector(`#notes [data-line="${n}"]`)?.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); });

// ---- the editor ----
const same = l => l.trim().replace(/"/g, "'").replace(/\s+/g, ' ').replace(/;$/, '');
function redraw() {
  const src = $('code').value; $('paint').innerHTML = paint(src) + '\n';
  // tick each line of the listing as it is typed, counting repeats
  const have = new Map(); for (const l of src.split('\n')) have.set(same(l), (have.get(same(l)) || 0) + 1);
  const want = now.code.split('\n'); document.querySelectorAll('#listing div').forEach((d, i) => { const k = same(want[i]), n = have.get(k) || 0; const ok = k && n > 0; if (ok) have.set(k, n - 1); d.classList.toggle('typed', !!ok); });
}
$('code').addEventListener('input', () => { redraw(); keep(now.id, { code: $('code').value }); });
let free = false;
$('code').addEventListener('keydown', e => {
  const el = $('code'), put = s => { if (!document.execCommand('insertText', false, s)) { el.setRangeText(s, el.selectionStart, el.selectionEnd, 'end'); el.dispatchEvent(new Event('input')); } };
  if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) { e.preventDefault(); run(); }
  else if (e.isComposing) return;
  else if (e.key === 'Escape') free = true;
  else if (e.key === 'Tab') {
    if (free) { free = false; return; } e.preventDefault();
    const head = el.value.lastIndexOf('\n', el.selectionStart - 1) + 1;
    if (e.shiftKey) { if (el.value.startsWith('  ', head)) { const p = el.selectionStart; el.setSelectionRange(head, head + 2); document.execCommand('delete'); el.setSelectionRange(Math.max(head, p - 2), Math.max(head, p - 2)); } } else put('  ');
  } else if (e.key === 'Enter' && !e.shiftKey) {
    e.preventDefault(); el.parentNode.scrollLeft = 0; const before = el.value.slice(0, el.selectionStart).split('\n').pop(), ind = before.match(/^\s*/)[0];
    put('\n' + ind + (/[({[]\s*$|=>\s*$|<[A-Za-z][^/]*>\s*$|^\s*<[A-Za-z][\w.]*$/.test(before) && !/<\/|\/>/.test(before) ? '  ' : ''));
  } else if (/^[)}\]]$/.test(e.key) && el.selectionStart === el.selectionEnd) {
    const head = el.value.lastIndexOf('\n', el.selectionStart - 1) + 1, before = el.value.slice(head, el.selectionStart);
    if (/^(  )+$/.test(before)) { e.preventDefault(); el.setSelectionRange(el.selectionStart - 2, el.selectionStart); put(e.key); }
  } else if (/^[/>]$/.test(e.key) && el.selectionStart === el.selectionEnd) {
    // a closing tag, or the /> of a tag spread over lines, steps back out
    const head = el.value.lastIndexOf('\n', el.selectionStart - 1) + 1, before = el.value.slice(head, el.selectionStart), sign = before.trim();
    if (/^(  )+/.test(before) && sign === (e.key === '/' ? '<' : '/')) { e.preventDefault(); el.setSelectionRange(head, el.selectionStart); put(before.slice(2) + e.key); }
  } else free = false;
});
$('again').addEventListener('click', () => {
  if ($('again').textContent !== 'Clear it all?') { $('again').textContent = 'Clear it all?'; return; }
  $('again').textContent = 'Start over'; $('code').value = ''; redraw(); keep(now.id, { code: '' }); halt(); $('code').focus();
});
$('again').addEventListener('blur', () => { $('again').textContent = 'Start over'; });

// ---- running it ----
const quietly = console.error;
function halt() { turn++; try { stop(); } catch {} stop = () => {}; console.error = quietly; $('screen').textContent = ''; $('says').textContent = ''; $('says').className = ''; $('verdict').textContent = ''; }
function say(kind, text) { const p = $('says'); if (p.textContent.length > 4000) return; if (kind === 'log' && !p.textContent) p.className = 'log'; if (kind !== 'log') p.className = ''; p.textContent += (p.textContent ? '\n' : '') + text; }
async function run() {
  if (!now) return; halt(); const t = turn, step = now, code = $('code').value; keep(step.id, { code });
  const list = $('checks'); list.innerHTML = step.checks.map(([s]) => `<li><i>·</i><span>${esc(s)}</span></li>`).join('');
  const found = await check(step, code); if (t !== turn) return;
  let broke = '';
  const fail = e => { const s = explain(e); if (t === turn && !$('says').textContent.includes(s)) { say('error', s); keep(step.id, { last: s }); } broke = s; };
  console.error = (...a) => { const s = String(a[0]).replace(/%[sdoO]/g, () => String(a.splice(1, 1)[0] ?? '')).split('\n')[0].trim(); if (/React|key|prop|state|component|hook|render|value/i.test(s) && !/error boundary|recreate this component/i.test(s)) say('warn', 'React warns: ' + s); quietly(...a); };
  try { const { Comp } = load(code, realClock, say); stop = mount(Comp, $('screen'), fail); } catch (e) { fail(e); }
  $('screen-box').scrollIntoView({ block: 'nearest' });
  const passed = !broke && found.length > 0 && found.every(f => f.ok);
  const still = document.documentElement.hasAttribute('data-reduce-motion') || matchMedia('(prefers-reduced-motion: reduce)').matches;
  keep(step.id, { ...(passed ? { passed: true, good: code } : {}), last: broke || found.filter(f => !f.ok).map(f => f.say + ': ' + f.why).join('\n') || 'ran' });
  if (broke && found.every(f => !f.ok)) { menu(); return; } // one error, said once
  for (const [i, f] of found.entries()) {
    const li = list.children[i]; li.className = f.ok ? 'yes land' : 'no'; li.firstChild.textContent = f.ok ? '✓' : '✗'; li.firstChild.setAttribute('aria-label', f.ok ? 'passed' : 'not yet');
    if (!f.ok) { const s = document.createElement('small'); s.textContent = f.why; li.append(s); }
    if (!still) { await new Promise(r => setTimeout(r, 170)); if (t !== turn) return; }
  }
  if (step.own) return;
  const left = found.filter(f => !f.ok).length; $('verdict').textContent = passed ? 'That works.' : `${left} still to go.`;
  if (passed) $('next').hidden = false; menu(); (passed ? $('next') : $('verdict')).scrollIntoView({ block: 'nearest' });
}
$('run').addEventListener('click', run);
addEventListener('error', e => { if (/your-code/.test(e.error?.stack || '') && now && stop) { say('error', explain(e.error)); keep(now.id, { last: explain(e.error) }); } });

// ---- the first screen: real React, and a real record of what it touched ----
const demo = `function Cat({ name, lives }) {
  return (
    <div>
      <h1>{name}</h1>
      <p>{lives} lives left</p>
      <p>{'♥'.repeat(lives)}</p>
    </div>
  );
}`;
$('demo-code').innerHTML = paint(demo);
const { Comp: Cat } = load(demo.replace('function', 'export default function'), realClock), screen = $('demo-screen'), root = ReactDOM.createRoot(screen);
const draw = () => { $('lives-out').textContent = $('lives').value; ReactDOM.flushSync(() => root.render(React.createElement(Cat, { name: $('cat').value, lives: Number($('lives').value) }))); };
draw();
const parts = [...screen.querySelectorAll('h1,p')], called = ['the name', 'the number', 'the hearts'];
new MutationObserver(list => {
  const hit = parts.filter(p => list.some(m => p.contains(m.target))); if (!hit.length) return;
  for (const p of hit) { p.classList.remove('touched'); void p.offsetWidth; p.classList.add('touched'); }
  const names = hit.map(p => called[parts.indexOf(p)]).join(' and '), rest = called.filter((_, i) => !hit.includes(parts[i])).join(' and ');
  $('touched').textContent = `React called Cat again and changed ${names}. It left ${rest} alone.`;
}).observe(screen, { childList: true, characterData: true, subtree: true });
$('lives').addEventListener('input', draw); $('cat').addEventListener('input', draw);

addEventListener('hashchange', go);
const begin = d => { if (d?.work) for (const id in d.work) if ((d.work[id].at || 0) > (work[id]?.at || 0)) work[id] = d.work[id]; go(); menu(); connect(); };
window.claude?.hot?.snapshot?.(() => ({ work }));
window.claude?.hot?.ready ? window.claude.hot.ready(begin) : begin(window.claude?.hot?.data);
}
