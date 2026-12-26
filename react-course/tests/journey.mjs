// node tests/journey.mjs   (PW=<folder with node_modules/playwright-core>, optional SHOTS=<folder>, URL=<page>)
// Every listing passes. Every cheat fails, at the check it should. Then the lessons are typed by keyboard.
import { createRequire } from 'node:module'; import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const { chromium, webkit } = createRequire((process.env.PW || process.cwd()) + '/x.js')('playwright-core');
const root = path.resolve(import.meta.dirname, '..'), types = { html: 'text/html', js: 'text/javascript', css: 'text/css', woff2: 'font/woff2' };
// the same kind of policy as the published page: inline scripts allowed, eval refused
const csp = "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; font-src 'self'; img-src data:";
const server = http.createServer((q, r) => { const f = path.join(root, q.url === '/' ? 'index.html' : path.normalize(q.url.split('?')[0])); if (!f.startsWith(root) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': types[f.split('.').pop()] || 'text/plain', 'content-security-policy': csp }); r.end(fs.readFileSync(f)); });
await new Promise(d => server.listen(0, '127.0.0.1', d)); const url = `http://127.0.0.1:${server.address().port}/`;
let bad = 0; const ok = (yes, what) => { if (!yes) { bad++; console.log('FAIL', what); } };

// [step, change, which check must fail (1-based), words its reason must contain]
const swap = (a, b) => s => { if (!s.includes(a)) throw new Error('cheat lost its place: ' + a); return s.replaceAll(a, b); };
const cheats = [
  ['component', swap('Nine lives', ''), 1, 'nothing in it'], ['component', swap('export default ', ''), 1, 'export default'],
  ['braces', swap('{lives - used}', '7'), 3, 'typed in'], ['braces', swap("{'♥'.repeat(lives - used)}", '♥♥♥♥♥♥♥'), 3, 'typed in'], ['braces', swap('used = 2', 'used = 3'), 1, 'should make'],
  ['props', swap('.repeat(left)', '.repeat(4)'), 2, 'Both lines'], ['props', () => `export default function App() { return <div><p>♥♥</p><p>♥</p></div>; }`, 3, 'one component'],
  ['state', s => s.replace("const [lives, setLives] = useState(9)", 'let lives = 9').replace('setLives(lives - 1)', 'lives = lives - 1'), 2, 'After one press'], ['state', swap('() => setLives', 'setLives'), 1, 'Too many re-renders'],
  ['snapshot', swap('n => n - 1', 'lives - 1'), 1, 'After one press'], ['snapshot', s => s.replace(/(\s+setLives\(n => n - 1\);)+/, ' setLives(lives - 3);'), 2, 'plain subtraction'],
  ['choose', swap('lives <= 3', 'lives <= 4'), 2, 'already showing'], ['choose', swap("{lives === 1 ? 'life' : 'lives'}", 'lives'), 3, 'At one life'], ['choose', s => s.replace(/  if \(lives === 0\) \{[\s\S]*?\n  \}\n/, ''), 4, 'no <p>'], ['choose', swap('setLives(9)', 'setLives(1)'), 4, '9 lives'],
  ['lists', swap(' key={cat.id}', ''), 3, 'no key'], ['lists', swap('cat.id}', '"x"}'), 3, 'share'], ['lists', () => `export default function App() { return <ul><li key="1">a</li><li key="2">b</li><li key="3">c</li></ul>; }`, 2, 'inside map'],
  ['input', swap('onChange={e => setText(e.target.value)}', ''), 1, 'I typed'], ['input', swap("    if (text.trim() === '') return;\n", ''), 5, 'added a line'], ['input', swap("    setText('');\n", ''), 3, 'still says'], ['input', swap('[...sent, text]', '[text, ...sent]'), 4, 'two, one'], ['input', swap('value={text}', ''), 2, 'its own text'],
  ['lift', swap('left={lives}', 'left={9}'), 2, 'After one press'], ['lift', () => `import {useState} from 'react'; export default function App() { const [n, set] = useState(9); return <div><p>{'♥'.repeat(n)}</p><button onClick={() => set(n - 1)}>x</button></div>; }`, 3, 'two components'],
  ['effect', swap('    return () => cancelAnimationFrame(id);\n', ''), 3, 'kept ticking'], ['effect', swap('setFrame(f => f + 1)', 'setFrame(frame + 1)'), 2, 'counted'], ['effect', swap('useState(0)', 'useState(5)'), 0], 
  ['depends', swap('[fast]', '[]'), 2, 'counted 3'], ['depends', swap('    return () => clearInterval(id);\n', ''), 3, 'counted'],
  ['film', swap('% 240', ''), 4, 'back at scene one'], ['film', swap('40 - f', '0'), 2, 'still'], ['film', swap('to={120}', 'to={60}'), 3, 'ended before'],
  ['game', swap('(step)', '(g => g)'), 1, 'went from'], ['game', swap(': 0,\n  };', ': game.score,\n  };'), 4, 'missed'], ['game', swap('< 12', '< 0'), 3, 'caught two'], ['game', swap('({ ...g, x })', '({ ...g })'), 2, 'I moved'], ['game', swap('    return () => clearInterval(id);\n', ''), 5, 'kept running'],
];

const only = process.argv[2];
for (const [name, kind] of [['chromium', chromium], ['webkit', webkit]].filter(([n]) => !only || n === only)) {
  const browser = await kind.launch(kind === chromium ? { args: ['--mute-audio', '--disable-audio-output'] } : {}), page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  const errors = []; page.on('pageerror', e => errors.push(e.message)); page.on('console', m => { if (m.type() === 'error' && !/React warns|unique "key"|Warning/.test(m.text())) errors.push(m.text()); });
  await page.goto(url); const ids = await page.evaluate(() => STEPS.map(s => s.id));
  const test = (id, code) => page.evaluate(([id, code]) => ENGINE.check(STEPS.find(s => s.id === id), code), [id, code]);
  const code = Object.fromEntries(await page.evaluate(() => STEPS.map(s => [s.id, s.code])));
  for (const id of ids) {
    const r = await test(id, code[id]); ok(r.every(c => c.ok), `${name} ${id}: the listing fails: ${JSON.stringify(r.filter(c => !c.ok))}`);
    for (const [what, src] of [['empty', ''], ['a comment', '// hello'], ['a stub', 'export default function App() { return null; }']]) { const r = await test(id, src); ok(!r[0].ok || (id === 'depends' && false), `${name} ${id}: ${what} passes the first check`); ok(!r.every(c => c.ok), `${name} ${id}: ${what} passes`); }
    const i = ids.indexOf(id); if (i) ok(!(await test(id, code[ids[i - 1]])).every(c => c.ok), `${name} ${id}: the lesson before it passes`);
  }
  for (const [id, change, which, words] of cheats) {
    const r = await test(id, change(code[id])); if (!which) { ok(r.every(c => c.ok), `${name} ${id}: a fair variation fails ${JSON.stringify(r)}`); continue; }
    ok(!r[which - 1].ok && r[which - 1].why.includes(words), `${name} ${id}: cheat should fail check ${which} with “${words}”: ${JSON.stringify(r)}`);
  }
  // a different way of writing it is fine
  ok((await test('state', `import React from 'react'\nconst App = () => { const [n, change] = React.useState(9); return <button onClick={() => change(n - 1)}>{n}</button> }\nexport default App`)).every(c => c.ok), `${name}: another style of state fails`);
  const loop = await test('component', 'export default function App() { while (true) {} }'); ok(/Line|never ends/.test(loop[0].why) && /line 1 never ends/.test(loop[0].why), `${name}: endless loop: ${loop[0].why}`);
  const typo = await test('component', 'export default function App() {\n  return <h1>x</h2>;\n}'); ok(/Line 2/.test(typo[0].why), `${name}: typo: ${typo[0].why}`); console.log(name, 'typo says:', typo[0].why.split('\n')[0]);

  // typed by keyboard, in order, as he will
  for (const id of name === 'chromium' ? ids : ['component', 'input', 'game']) {
    await page.goto(url + '#' + id); await page.locator('#code').click(); await page.keyboard.press('ControlOrMeta+a'); await page.keyboard.press('Delete');
    const rows = code[id].split('\n');
    for (const [n, l] of rows.entries()) { if (n) await page.keyboard.press('Enter'); await page.keyboard.type(l.trim()); }
    const typed = await page.locator('#code').inputValue(), off = typed.split('\n').map((l, i) => l.trimEnd() === rows[i] ? null : `${i + 1}|${l}|${rows[i]}`).filter(Boolean);
    ok(!off.length, `${name} ${id}: the indenting drifts: ${off[0]}`);
    ok(await page.evaluate(() => [...document.querySelectorAll('#listing div')].every(d => d.classList.contains('typed') || !d.textContent.trim())), `${name} ${id}: some typed lines are not ticked`);
    await page.keyboard.press('ControlOrMeta+Enter'); await page.locator('#verdict').filter({ hasText: /./ }).waitFor({ timeout: 20000 });
    ok((await page.locator('#verdict').textContent()) === 'That works.', `${name} ${id}: typed by hand, says ${await page.locator('#verdict').textContent()} ${await page.locator('#says').textContent()} ${await page.locator('#checks').innerText()}`);
    ok(await page.locator('#next').isVisible(), `${name} ${id}: no Next`);
    if (process.env.SHOTS && name === 'chromium' && ['braces', 'input', 'game'].includes(id)) await page.screenshot({ path: `${process.env.SHOTS}/${id}.png` });
  }
  ok((await page.locator('nav a.done').count()) === (name === 'chromium' ? ids.length : 3), `${name}: menu ticks`);
  await page.reload(); ok((await page.locator('#code').inputValue()).length > 100, `${name}: code lost on reload`);
  ok(!errors.length, `${name} page errors: ${[...new Set(errors)].join(' | ')}`);

  for (const width of [1440, 1000, 720, 390, 320]) for (const id of ['start', 'braces', 'game', 'own']) {
    await page.setViewportSize({ width, height: 844 }); await page.goto(url + '#' + id); await page.waitForTimeout(80);
    const over = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth); ok(over <= 0, `${name} ${id} at ${width}: ${over}px too wide`);
    if (process.env.SHOTS && name === 'chromium' && [1440, 720, 390].includes(width) && id !== 'game') await page.screenshot({ path: `${process.env.SHOTS}/${id}-${width}.png`, fullPage: width < 1000 });
  }
  await browser.close();
}
server.close(); console.log(bad ? `${bad} FAILED` : `ALL PASS: ${cheats.length} variations`); process.exit(bad ? 1 : 0);
