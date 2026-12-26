// The lessons. Each `code` is the finished version of a step and also its test: tests/journey.mjs runs every
// check against it, and against cheats that must fail. A note is anchored to a piece of its line, so a note
// that no longer matches the code fails the build test.
// `from` starts the editor with the learner's own code from an earlier step.
// `checks` look at what the code does on screen. They look at the code itself only where behaviour can't tell.
{
const need = (ok, message) => { if (!ok) throw new Error(message); };
const hearts = el => (el.textContent.match(/[♥❤]/g) || []).length;
const isComponent = name => /^[A-Z]/.test(name || '');
const usesOf = (t, name) => t.find('JSXOpeningElement', n => n.name.name === name);
const number = el => { const m = el.textContent.match(/-?\d+/); return m ? Number(m[0]) : NaN; };

window.STEPS = [
{
  id: 'component', title: 'A component is a function',
  idea: `<p>A React app is built from <b>components</b>, and a component is a plain JavaScript function that returns a piece of screen. That is the whole foundation.</p>
<p>You never call it yourself. You hand it to React, and React calls it whenever it needs to know what the screen should look like.</p>`,
  code: `export default function App() {
  return <h1>Nine lives</h1>;
}`,
  notes: [
    ['export default', 'Makes this function the one the file hands out. Whoever starts the app asks the file for it. Here, that is this page.'],
    ['function App', 'An ordinary function. The capital letter matters: when you use a component as a tag, React reads <code>&lt;App /&gt;</code> as your function and <code>&lt;app /&gt;</code> as an HTML tag.'],
    ['return <h1>', 'The tag syntax is called <b>JSX</b>. It is not a string and not HTML. A compiler turns it into a function call, roughly <code>createElement(\'h1\', null, \'Nine lives\')</code>, which returns a small object <i>describing</i> a heading. React makes the real one.'],
  ],
  try: 'Change <code>&lt;/h1&gt;</code> to <code>&lt;/h2&gt;</code> and run it. JSX is checked before anything runs, so you get an error in place of a broken page.',
  read: 'learn/your-first-component',
  checks: [
    ['A heading is on the screen', t => need(t.q('h1').textContent.trim(), 'The <h1> is there, but it has nothing in it.')],
  ],
},
{
  id: 'braces', title: 'Curly braces let JavaScript in',
  idea: `<p>Inside JSX, everything is text until you open a curly brace. Between <code>{</code> and <code>}</code> you are back in JavaScript, and whatever the expression works out to goes on the screen.</p>`,
  code: `export default function App() {
  const lives = 9;
  const used = 2;

  return (
    <div>
      <h1>{lives - used} lives left</h1>
      <p>{'♥'.repeat(lives - used)}</p>
    </div>
  );
}`,
  notes: [
    ['const lives', 'Normal variables, made fresh each time React calls the function. They live for one call.'],
    ['return (', 'The bracket has to open on the same line as <code>return</code>. JavaScript ends a bare <code>return</code> at the end of its line, so without it the function would return nothing.'],
    ['<div>', 'A component returns one thing, so the heading and the paragraph need a parent around them.'],
    ['{lives - used}', 'Braces take an <b>expression</b>: something with a value. An <code>if</code> or a <code>for</code> is a statement, has no value, and can\'t go here.'],
    ["'♥'.repeat", 'Any expression works, method calls included. <code>repeat(7)</code> returns the heart seven times in one string. To copy a heart: ♥'],
  ],
  try: 'Move the <code>(</code> down onto its own line, so <code>return</code> stands alone. Predict what appears before you run it.',
  read: 'learn/javascript-in-jsx-with-curly-braces',
  checks: [
    ['The heading says 7', t => need(number(t.q('h1')) === 7, `The heading says “${t.q('h1').textContent}”. 9 take away 2 should make it start with 7.`)],
    ['Seven hearts underneath', t => need(hearts(t.q('p')) === 7, `I counted ${hearts(t.q('p'))} hearts in the <p>.`)],
    ['JavaScript works both out, rather than you typing the answers', t => {
      const worked = tag => t.find('JSXElement', n => n.openingElement.name.name === tag)
        .some(n => n.children.some(c => c.type === 'JSXExpressionContainer' && !/Literal$|JSXEmpty/.test(c.expression.type)));
      need(worked('h1'), 'The number in the <h1> is typed in. Put an expression in curly braces there.');
      need(worked('p'), 'The hearts in the <p> are typed in. Put an expression in curly braces there.');
    }],
  ],
},
{
  id: 'props', title: 'Props are arguments',
  idea: `<p>A function with no arguments does the same thing every time. <b>Props</b> are how you pass arguments to a component, and they are written like HTML attributes.</p>
<p>This is where components start to pay: write one once, then use it as a tag of your own, as often as you like, with different props.</p>`,
  code: `function Lives({ name, left }) {
  return (
    <p>
      {name}: {'♥'.repeat(left)}
    </p>
  );
}

export default function App() {
  return (
    <div>
      <Lives name="Black cat" left={9} />
      <Lives name="Old cat" left={3} />
    </div>
  );
}`,
  notes: [
    ['{ name, left }', 'React passes every prop in <b>one object</b>. The braces here are not JSX braces: they unpack that object into two variables. Think of a C++ function that takes one struct, with the struct taken apart in the parameter list.'],
    ['{name}:', 'Two expressions with plain text between them. The colon and the space are just characters on the page.'],
    ['<Lives name="Black cat"', 'A string prop can use quotes. Anything else needs braces, so <code>left={9}</code> is the number 9 and <code>left="9"</code> would be the string.'],
    ['<Lives name="Old cat"', 'The same function, called a second time with other arguments. Props go one way, from parent to child, and the child never changes them.'],
  ],
  try: 'Add a third cat with no <code>left</code> at all. A missing prop is <code>undefined</code>. What does <code>repeat</code> do with that?',
  read: 'learn/passing-props-to-a-component',
  checks: [
    ['Two lines, one for each cat', t => need(t.all('p').length >= 2, `I found ${t.all('p').length} <p> on the screen, and expected two.`)],
    ['The two cats have different numbers of hearts', t => {
      const [a, b] = t.all('p').map(hearts);
      need(a > 0 && b > 0, 'At least one of the lines has no hearts.');
      need(a !== b, `Both lines have ${a} hearts. Each should show its own left prop.`);
    }],
    ['Both lines come from one component', t => {
      const names = t.find('JSXOpeningElement', n => isComponent(n.name.name) && n.attributes.length).map(n => n.name.name);
      need(names.some(n => names.filter(m => m === n).length >= 2), 'Write one component and use its tag twice, with different props.');
    }],
  ],
},
{
  id: 'state', title: 'State: what React remembers',
  idea: `<p>A variable inside a component dies when the function returns. A button that counts needs a value that survives, and it needs React to know when that value changes. That is <b>state</b>.</p>
<p><code>useState</code> gives you both: a value React keeps between calls, and a function to change it. Calling that function tells React to <b>call your component again</b>. The new call sees the new value and returns a new description, and React changes only the parts of the page that differ.</p>`,
  code: `import { useState } from 'react';

export default function App() {
  const [lives, setLives] = useState(9);

  return (
    <button onClick={() => setLives(lives - 1)}>
      {lives}
    </button>
  );
}`,
  notes: [
    ['import { useState }', 'Takes one function out of the React library. Functions that start with <code>use</code> are <b>hooks</b>: they connect your component to something React looks after.'],
    ['const [lives, setLives]', '<code>useState</code> returns an array of two things, unpacked here into two names. The names are yours; “thing, setThing” is the custom.'],
    ['onClick={() =>', '<code>onClick</code> wants a function to call <i>later</i>. <code>() =&gt; …</code> makes one. Writing <code>onClick={setLives(lives - 1)}</code> would call it <i>now</i>, on every render, and each call would cause another render.'],
    ['{lives}', 'Nothing here says “update the number”. It says what the number is. React does the updating.'],
  ],
  try: 'The question from our chat. Replace the state with <code>let lives = 9;</code>, make the click do <code>lives = lives - 1</code>, and press the button five times. What is in <code>lives</code>, and why does the screen still say 9? Tell me in the chat.',
  read: 'learn/state-a-components-memory',
  checks: [
    ['The button starts at 9', t => need(number(t.q('button')) === 9, `The button says “${t.q('button').textContent}”.`)],
    ['One press makes it 8', async t => { await t.click('button'); need(number(t.q('button')) === 8, `After one press it says “${t.q('button').textContent}”.`); }],
    ['Five presses make it 4', async t => { for (let i = 0; i < 5; i++) await t.click('button'); need(number(t.q('button')) === 4, `After five presses it says “${t.q('button').textContent}”.`); }],
  ],
},
{
  id: 'snapshot', title: 'State is a snapshot', from: 'state',
  idea: `<p>This one catches nearly everybody. <code>setLives</code> does not change <code>lives</code>. It asks for a <b>new call</b> of your function, in which <code>lives</code> will be different. For the rest of <i>this</i> call, <code>lives</code> is a constant.</p>
<p>So if one press should cost three lives, <code>setLives(lives - 1)</code> three times says “make it 8” three times. When the next value depends on the last one, pass a function, and React feeds each one the latest value.</p>`,
  code: `import { useState } from 'react';

export default function App() {
  const [lives, setLives] = useState(9);

  function fall() {
    setLives(n => n - 1);
    setLives(n => n - 1);
    setLives(n => n - 1);
  }

  return <button onClick={fall}>{lives}</button>;
}`,
  notes: [
    ['function fall()', 'A function inside a function. It can see <code>lives</code> and <code>setLives</code> because it was made in the same call.'],
    ['setLives(n => n - 1);', '“Take whatever the value is by then, and subtract one.” React queues the three and runs them in order: 9 → 8 → 7 → 6. It then calls <code>App</code> once, not three times.'],
    ['onClick={fall}', 'The function itself, with no brackets after it. <code>fall()</code> would run it during the render.'],
  ],
  try: 'Change all three to <code>setLives(lives - 1)</code>. Write down what one press will show, then run it.',
  read: 'learn/queueing-a-series-of-state-updates',
  checks: [
    ['One press takes 9 to 6', async t => {
      need(number(t.q('button')) === 9, `It should start at 9, and it says “${t.q('button').textContent}”.`);
      await t.click('button');
      need(number(t.q('button')) === 6, `After one press it says “${t.q('button').textContent}”.`);
    }],
    ['The setter is given a function', t => need(
      t.find('CallExpression', n => /^set[A-Z]/.test(n.callee.name || '') && /Function/.test(n.arguments[0]?.type || '')).length,
      'It gets to 6, but by plain subtraction. Pass the setter a function, such as n => n - 1.')],
  ],
},
{
  id: 'choose', title: 'One thing or another', from: 'state',
  idea: `<p>React has no special syntax for “show this if”. You use JavaScript, in one of three ways: an early <code>return</code> for a whole different screen, <code>a ? b : c</code> to pick between two things, and <code>a &amp;&amp; b</code> for something or nothing.</p>
<p>Notice that you never hide anything. You describe the screen for the current state, and whatever you leave out is gone.</p>`,
  code: `import { useState } from 'react';

export default function App() {
  const [lives, setLives] = useState(9);

  if (lives === 0) {
    return <button onClick={() => setLives(9)}>Again</button>;
  }

  return (
    <div>
      <button onClick={() => setLives(lives - 1)}>Fall</button>
      <p>{lives} {lives === 1 ? 'life' : 'lives'}</p>
      {lives <= 3 && <p>Careful.</p>}
    </div>
  );
}`,
  notes: [
    ['useState(9)', 'Hooks go at the top, above any early <code>return</code>. React matches each one to its stored value by the <b>order</b> they are called in, so every call must run the same hooks.'],
    ['if (lives === 0)', 'Up here you are in ordinary JavaScript, so a real <code>if</code> is fine. <code>===</code> compares without converting types.'],
    ["? 'life' : 'lives'", 'The same conditional expression as in C++. It has a value, so it can sit inside braces.'],
    ['lives <= 3 &&', '<code>&amp;&amp;</code> gives back its left side if that is false, and its right side if not. React draws nothing for <code>false</code>. It <i>does</i> draw <code>0</code>, so put a real comparison on the left, never a bare number.'],
  ],
  try: 'Inside the braces, swap <code>lives &lt;= 3 &amp;&amp;</code> for a real <code>if (lives &lt;= 3)</code>. Read the error, and say why it can\'t work.',
  read: 'learn/conditional-rendering',
  checks: [
    ['It starts on 9 lives with no warning', t => {
      need(/9 lives/.test(t.text()), `The screen says “${t.text()}”. It should include “9 lives”.`);
      need(t.all('p').length === 1, 'There should be one <p> at the start. The warning is for 3 lives or fewer.');
    }],
    ['The warning arrives at 3 lives, not before', async t => {
      for (let i = 0; i < 5; i++) await t.click('button');
      need(t.all('p').length === 1, 'The warning is already showing at 4 lives.');
      await t.click('button');
      need(t.all('p').length === 2, 'At 3 lives there should be a second <p>.');
    }],
    ['It says “1 life”, not “1 lives”', async t => {
      for (let i = 0; i < 8; i++) await t.click('button');
      need(/1 life/.test(t.text()), `At one life the screen says “${t.text()}”.`);
    }],
    ['At 0 there is only a button, and it starts again', async t => {
      for (let i = 0; i < 9; i++) await t.click('button');
      need(!t.all('p').length, 'At 0 lives there should be no <p> left, only the button.');
      await t.click('button');
      need(/9 lives/.test(t.text()), `After pressing it the screen says “${t.text()}”. It should be back to 9 lives.`);
    }],
  ],
},
{
  id: 'lists', title: 'Lists, and why they need keys',
  idea: `<p>There is no loop syntax either. To draw a list, turn an array of data into an array of JSX with <code>map</code>, and put that in braces.</p>
<p>Each item needs a <b>key</b>. When the list changes, React has an old list and a new one, and must work out which item is which. The key is the item's identity. Without it React goes by position, and if a row moves, things like half-typed text can end up in the wrong row.</p>`,
  code: `const cats = [
  { id: 'a', name: 'Black cat', lives: 9 },
  { id: 'b', name: 'Old cat', lives: 3 },
  { id: 'c', name: 'Kitten', lives: 8 },
];

export default function App() {
  return (
    <ul>
      {cats.map(cat => (
        <li key={cat.id}>
          {cat.name}: {cat.lives}
        </li>
      ))}
    </ul>
  );
}`,
  notes: [
    ['const cats', 'Data that never changes sits outside the component, so it is made once and not on every render.'],
    ['cats.map(cat =>', '<code>map</code> calls your function on each item and returns a new array of the results. Here the results are JSX. <code>std::transform</code> does the same job.'],
    ['key={cat.id}', 'Something from the data that belongs to this item alone. The key is for React: it isn\'t shown, and your component can\'t read it as a prop.'],
    ['))}', 'Three closings, inside out: the bracket around the JSX, the call to <code>map</code>, and the brace that opened JavaScript.'],
  ],
  try: 'Delete <code>key={cat.id}</code> and run it. The list looks right, and the check still fails. React only warns, because the damage comes later, when rows move.',
  read: 'learn/rendering-lists',
  checks: [
    ['Three cats in the list', t => need(t.all('li').length === 3, `I found ${t.all('li').length} <li>, and expected three.`)],
    ['The rows come from map', t => need(
      t.find('CallExpression', n => n.callee.property?.name === 'map').length && t.find('JSXOpeningElement', n => n.name.name === 'li').length === 1,
      'Write one <li>, inside map, and let the array make the rest.')],
    ['Every row has its own key', t => {
      const keys = t.all('li').map(t.keyOf);
      need(keys.every(k => k !== null), 'The rows have no key, so React can only tell them apart by position.');
      need(new Set(keys).size === keys.length, 'Two rows share a key.');
    }],
  ],
},
{
  id: 'input', title: 'A text box that state owns',
  idea: `<p>This is the message box of any chat app, this one included, at its smallest. Left alone, a text box keeps its own text. In React you usually turn that round: the text lives in state, the box shows the state, and typing changes the state.</p>
<p>It sounds like a detour. The reward is that the text is an ordinary variable: to empty the box you set it to <code>''</code>, and to check it you just look.</p>`,
  code: `import { useState } from 'react';

export default function App() {
  const [text, setText] = useState('');
  const [sent, setSent] = useState([]);

  function send() {
    if (text.trim() === '') return;
    setSent([...sent, text]);
    setText('');
  }

  return (
    <div>
      <input
        value={text}
        onChange={e => setText(e.target.value)}
      />
      <button onClick={send}>Send</button>
      <ul>
        {sent.map((line, i) => <li key={i}>{line}</li>)}
      </ul>
    </div>
  );
}`,
  notes: [
    ['useState([])', 'A component can have as much state as it likes. This one is a list, empty to begin with.'],
    ["if (text.trim() === '') return;", '<code>trim</code> removes the spaces at both ends, so a message made only of spaces counts as empty.'],
    ['[...sent, text]', 'A <b>new</b> array: everything in the old one, then the new message. Never <code>sent.push(text)</code>. React compares the old state with the new one, and an array you changed in place is still the same array.'],
    ['value={text}', 'The box shows whatever <code>text</code> is, and nothing else.'],
    ['onChange={e =>', 'Runs on every keystroke. <code>e</code> is the event, <code>e.target</code> is the box, and <code>e.target.value</code> is what it would now say. The loop is: key, state, render, box.'],
    ['key={i}', 'The position as key is safe here only because lines are added at the end and never move. With anything that can be reordered or deleted, use a real id.'],
  ],
  try: 'Delete the <code>onChange</code> line, run it, and type in the box. Say why nothing happens before you read the message.',
  read: 'reference/react-dom/components/input',
  checks: [
    ['Typing shows up in the box', async t => { await t.type('input', 'hello'); need(t.q('input').value === 'hello', `I typed “hello” and the box says “${t.q('input').value}”.`); }],
    ['State owns the box', t => need(usesOf(t, 'input').some(n => n.attributes.some(a => a.name?.name === 'value')), 'The box has no value prop, so it is keeping its own text.')],
    ['Send adds the message and empties the box', async t => {
      await t.type('input', 'hello'); await t.click('button');
      need(t.all('li').length === 1 && /hello/.test(t.q('li').textContent), 'After sending “hello” it should be the one item in the list.');
      need(t.q('input').value === '', `The box still says “${t.q('input').value}”.`);
    }],
    ['A second message goes underneath the first', async t => {
      await t.type('input', 'one'); await t.click('button'); await t.type('input', 'two'); await t.click('button');
      need(t.all('li').map(l => l.textContent).join() === 'one,two', `I sent “one” then “two”. The list says “${t.all('li').map(l => l.textContent).join(', ')}”.`);
    }],
    ['An empty message isn’t sent', async t => {
      await t.click('button'); await t.type('input', '   '); await t.click('button');
      need(!t.all('li').length, 'Pressing Send with nothing but spaces added a line.');
    }],
  ],
},
{
  id: 'lift', title: 'Two components, one state',
  idea: `<p>The button and the hearts are now separate components, and both care about the same number. Neither can see inside the other. So the state moves up to the nearest parent they share.</p>
<p>From there the value goes <b>down</b> as a prop, and a function goes down too, so the child can report <b>up</b>. Data down, events up: most React apps, however large, are this shape repeated.</p>`,
  code: `import { useState } from 'react';

function Hearts({ left }) {
  return <p>{'♥'.repeat(left)}</p>;
}

function FallButton({ onFall }) {
  return <button onClick={onFall}>Fall</button>;
}

export default function App() {
  const [lives, setLives] = useState(9);

  return (
    <div>
      <Hearts left={lives} />
      <FallButton onFall={() => setLives(lives - 1)} />
    </div>
  );
}`,
  notes: [
    ['function Hearts', 'No state of its own. The same <code>left</code> always gives the same hearts, which makes it easy to trust and to reuse.'],
    ['{ onFall }', 'A function passed as a prop. The button knows that something should happen when it is pressed, and not what. The <code>on…</code> name is the custom.'],
    ['useState(9)', 'The one copy of the number. With a copy in each component, the two would drift apart.'],
    ['<Hearts left={lives} />', 'Data down. When <code>lives</code> changes, <code>App</code> runs again and so does <code>Hearts</code>, with the new number.'],
    ['<FallButton onFall=', 'Events up. The arrow function is made in <code>App</code>, where <code>setLives</code> is in reach, and is called from the button.'],
  ],
  try: 'Press Fall ten times. Read the error, then fix it your own way. One line is enough.',
  read: 'learn/sharing-state-between-components',
  checks: [
    ['Nine hearts to begin with', t => need(hearts(t.q('p')) === 9, `I counted ${hearts(t.q('p'))} hearts.`)],
    ['Pressing the button takes one away', async t => { await t.click('button'); need(hearts(t.q('p')) === 8, `After one press I counted ${hearts(t.q('p'))} hearts.`); }],
    ['The hearts and the button are two components, both given props', t => {
      const names = new Set(t.find('JSXOpeningElement', n => isComponent(n.name.name) && n.attributes.length).map(n => n.name.name));
      need(names.size >= 2, 'App should use two components of yours, each with a prop.');
    }],
    ['There is one copy of the state', t => {
      const n = t.find('CallExpression', c => (c.callee.name || c.callee.property?.name) === 'useState').length;
      need(n === 1, `useState is called in ${n} places. One is enough, in App.`);
    }],
  ],
},
{
  id: 'effect', title: 'Effects: a clock from outside',
  idea: `<p>So far everything started with a click. Animation needs something that ticks by itself: the browser's frame clock, which is outside React. An <b>effect</b> is how a component connects to something outside, and how it lets go.</p>
<p>This also makes your first <b>custom hook</b>, a function of your own that uses hooks. It gives a component the current frame number, which is just what <code>useCurrentFrame()</code> gives every scene in your fn. film.</p>`,
  code: `import { useState, useEffect } from 'react';

function useFrame() {
  const [frame, setFrame] = useState(0);

  useEffect(() => {
    let id = requestAnimationFrame(function tick() {
      setFrame(f => f + 1);
      id = requestAnimationFrame(tick);
    });
    return () => cancelAnimationFrame(id);
  }, []);

  return frame;
}

export default function App() {
  const frame = useFrame();
  return <h1>{frame}</h1>;
}`,
  notes: [
    ['function useFrame()', 'The <code>use</code> at the front tells React\'s tools, and anyone reading, that the rules of hooks apply inside. It returns a number, not JSX, so it is a hook and not a component.'],
    ['useEffect(() =>', 'React runs this function <i>after</i> the screen has been updated. A render should only work out a description. Starting clocks, listening and fetching go in here.'],
    ['requestAnimationFrame(function tick()', 'Asks the browser to call <code>tick</code> just before it next draws. It is given a name so that it can ask for itself again.'],
    ['setFrame(f => f + 1)', 'The function form is essential here. <code>tick</code> was made in the first render, where <code>frame</code> is 0 for ever. <code>frame + 1</code> would be 1 every time.'],
    ['return () => cancelAnimationFrame', 'The <b>cleanup</b>. React calls it when the component leaves the screen. Think of it as the destructor to the effect\'s constructor.'],
    ['}, []);', 'The <b>dependency list</b>: run the effect again when one of these changes. Empty means start once and stop once. Leave it out altogether and it restarts after every render.'],
  ],
  try: 'Delete the cleanup line and run it. It looks perfect, and the third check fails: the clock is still running after the component has gone.',
  read: 'learn/synchronizing-with-effects',
  checks: [
    ['The number goes up by itself', async t => {
      const a = number(t.q('h1')); await t.frames(10); const b = number(t.q('h1'));
      need(b > a, `Ten frames went by and it went from ${a} to ${b}.`);
    }],
    ['It counts every frame', async t => {
      const a = number(t.q('h1')); await t.frames(30); const b = number(t.q('h1'));
      need(b - a === 30, `Thirty frames went by and it counted ${b - a}.`);
    }],
    ['It stops when the component goes away', async t => {
      await t.frames(3); t.unmount(); await t.frames(3);
      need(t.pending() === 0, 'I removed the component and its clock kept ticking. Return a cleanup function from the effect.');
    }],
  ],
},
{
  id: 'depends', title: 'When an effect should start again',
  idea: `<p>The dependency list decides when an effect lets go and starts again. Here a timer has a speed, and the speed is state. When it changes, the old timer has to stop and a new one start.</p>
<p>The rule is simple: list everything from the component that the effect reads. Leave one out and the effect carries on using the value it saw when it started.</p>`,
  code: `import { useState, useEffect } from 'react';

export default function App() {
  const [fast, setFast] = useState(false);
  const [n, setN] = useState(0);

  useEffect(() => {
    const gap = fast ? 100 : 1000;
    const id = setInterval(() => setN(v => v + 1), gap);
    return () => clearInterval(id);
  }, [fast]);

  return (
    <button onClick={() => setFast(!fast)}>
      {n} {fast ? 'fast' : 'slow'}
    </button>
  );
}`,
  notes: [
    ['const gap', 'In milliseconds: ten ticks a second, or one.'],
    ['setInterval', 'Calls the function every <code>gap</code> milliseconds until told to stop, and returns a number that identifies this timer.'],
    ['clearInterval(id)', 'Runs <i>before every restart</i> as well as at the very end. Without it each press would add another timer on top of the last.'],
    ['[fast]', 'After each render React compares this with last time. The same: leave the effect alone. Different: clean up, then run it again. <code>n</code> isn\'t listed because the effect never reads it.'],
    ['setFast(!fast)', '<code>!</code> flips true and false, so one button does both jobs.'],
  ],
  try: 'Change <code>[fast]</code> to <code>[]</code>. The label will say fast. What will the number do?',
  read: 'learn/lifecycle-of-reactive-effects',
  checks: [
    ['It starts slow, about once a second', async t => {
      const a = number(t.q('button')); await t.wait(3050); const got = number(t.q('button')) - a;
      need(got === 3, `In three seconds it counted ${got}, and it should count 3.`);
    }],
    ['A press speeds it up', async t => {
      await t.click('button'); const a = number(t.q('button')); await t.wait(3050); const got = number(t.q('button')) - a;
      need(got >= 25, `After a press it counted ${got} in three seconds. At full speed it should be about 30.`);
      need(got <= 31, `After a press it counted ${got} in three seconds, which is too many. Is the old timer still running?`);
    }],
    ['Another press slows it down again', async t => {
      await t.click('button'); await t.wait(500); await t.click('button');
      const a = number(t.q('button')); await t.wait(3050); const got = number(t.q('button')) - a;
      need(got === 3, `Back on slow it counted ${got} in three seconds, and it should count 3.`);
    }],
    ['It stops when the component goes away', async t => { t.unmount(); need(t.pending() === 0, 'I removed the component and its timer kept running.'); }],
  ],
},
{
  id: 'film', title: 'Animation: a film is a function', from: 'effect',
  idea: `<p>Now put your clock to work. If the screen is a function of data, and the data is a frame number, then a film is a function: <b>picture = film(frame)</b>. Nothing here says “move” or “hide”. Each frame, you say where things are.</p>
<p>This is Remotion's idea, and <code>Show</code> is a small copy of the real <code>Show</code> in your fn. film, which decides when every scene is on the screen. Remotion then renders each frame and joins them into a video.</p>`,
  code: `import { useState, useEffect } from 'react';

function useFrame() {
  const [frame, setFrame] = useState(0);

  useEffect(() => {
    let id = requestAnimationFrame(function tick() {
      setFrame(f => f + 1);
      id = requestAnimationFrame(tick);
    });
    return () => cancelAnimationFrame(id);
  }, []);

  return frame;
}

function Show({ f, from, to, children }) {
  return f >= from && f < to ? children : null;
}

export default function App() {
  const f = useFrame() % 240;
  const y = Math.max(0, 40 - f);

  return (
    <div>
      <Show f={f} from={0} to={120}>
        <h1 style={{ transform: \`translateY(\${y}px)\` }}>
          Scene one
        </h1>
      </Show>
      <Show f={f} from={120} to={240}>
        <h1>Scene two</h1>
      </Show>
    </div>
  );
}`,
  notes: [
    ['function Show', '<code>children</code> is a prop you don\'t name when you pass it: whatever sits between <code>&lt;Show&gt;</code> and <code>&lt;/Show&gt;</code>. It lets a component wrap things it knows nothing about.'],
    ['? children : null', '<code>null</code> means draw nothing. When the frame leaves the range, the scene is taken off the page.'],
    ['% 240', 'The remainder after dividing by 240, so the count runs 0 to 239 and starts again. That is the loop.'],
    ['Math.max(0, 40 - f)', 'Starts 40 pixels low, rises one pixel a frame, and stays at 0 once it lands. The position is worked out from the frame, never stored.'],
    ['style={{', 'Two pairs of braces: the outer pair opens JavaScript, the inner pair is an object of styles.'],
    ['`translateY(${y}px)`', 'Backticks make a string with values in it. <code>${y}</code> drops the number in.'],
  ],
  try: 'Replace <code>40 - f</code> with <code>40 * 0.85 ** f</code>. The title now lands softly: fast at first, then slower and slower. One line of arithmetic is the whole of easing.',
  read: 'learn/reusing-logic-with-custom-hooks',
  checks: [
    ['One scene is on the screen at the start', t => need(t.all('h1').length === 1, `I found ${t.all('h1').length} <h1> on the first frame, and expected one.`)],
    ['The first title moves', async t => {
      const a = t.q('h1').getAttribute('style'); await t.frames(10); const b = t.q('h1').getAttribute('style');
      need(a, 'The first <h1> has no style, so it can’t move.');
      need(a !== b, `Ten frames later its style is still “${a}”.`);
    }],
    ['Scene two takes over at frame 120', async t => {
      const one = t.text(); await t.frames(118);
      need(t.text() === one, 'The first scene ended before frame 120.');
      await t.frames(4);
      need(t.all('h1').length === 1, `I found ${t.all('h1').length} <h1> after the cut, and expected one.`);
      need(t.text() !== one, 'It is past frame 120 and the first scene is still up.');
    }],
    ['It loops back to scene one', async t => { const one = t.text(); await t.frames(245); need(t.text() === one, 'After 240 frames it should be back at scene one.'); }],
  ],
},
{
  id: 'game', title: 'A game: catch the star',
  idea: `<p>A game is the same loop with a player in it. One object holds the whole state of the game, and one plain function, <code>step</code>, takes the state now and returns the state a moment later. React draws whatever it says.</p>
<p>Keeping the rules in a function outside the component is worth copying: <code>step</code> knows nothing about React or the screen, so you can test it alone. For hundreds of moving things, games draw straight to a canvas and leave React the menus and the score. For one star, this is plenty.</p>`,
  code: `import { useState, useEffect } from 'react';

const start = { x: 50, star: 50, y: 0, score: 0 };

function step(game) {
  if (game.y < 100) return { ...game, y: game.y + 1 };

  const caught = Math.abs(game.star - game.x) < 12;
  return {
    ...game,
    y: 0,
    star: (game.star + 37) % 100,
    score: caught ? game.score + 1 : 0,
  };
}

export default function App() {
  const [game, setGame] = useState(start);

  useEffect(() => {
    const id = setInterval(() => setGame(step), 16);
    return () => clearInterval(id);
  }, []);

  function move(e) {
    const box = e.currentTarget.getBoundingClientRect();
    const x = ((e.clientX - box.left) / box.width) * 100;
    setGame(g => ({ ...g, x }));
  }

  return (
    <div className="field" onPointerMove={move}>
      <b>{game.score}</b>
      <i style={{ left: game.star + '%', top: game.y + '%' }}>★</i>
      <u style={{ left: game.x + '%' }} />
    </div>
  );
}`,
  notes: [
    ['const start', 'Positions are percentages of the field, so the game works at any size.'],
    ['{ ...game, y: game.y + 1 }', 'A copy of the game with one field replaced. The old object is left alone, for the same reason you didn\'t use <code>push</code>.'],
    ['const caught', 'The star has reached the bottom. Is the paddle within 12 of it, on either side?'],
    ['(game.star + 37) % 100', 'The next star lands somewhere else. It looks random and isn\'t, so the same play always gives the same game. That makes it testable.'],
    ['setGame(step)', '<code>step</code> takes the old state and returns the new one, which is exactly the function the setter wants. No arrow needed.'],
    ['e.currentTarget', 'The element the handler is on, which is the whole field. <code>e.target</code> could be the star.'],
    ['({ ...g, x })', 'Short for <code>{ ...g, x: x }</code>. The round brackets are needed, or JavaScript would read the brace as the start of a function body.'],
    ['className="field"', '<code>className</code>, because <code>class</code> is a reserved word in JavaScript. This page has a style called <code>field</code> ready: it places the score, the star and the paddle.'],
  ],
  try: 'Make each star fall faster as the score goes up. It takes one change, inside <code>step</code>.',
  read: 'learn/extracting-state-logic-into-a-reducer',
  checks: [
    ['The star falls', async t => {
      const a = parseFloat(t.q('i').style.top); await t.wait(320); const b = parseFloat(t.q('i').style.top);
      need(b > a, `The star’s top went from ${a}% to ${b}%.`);
    }],
    ['The paddle follows the pointer', async t => {
      await t.move('.field', 20); need(Math.abs(parseFloat(t.q('u').style.left) - 20) < 2, `I moved to 20% and the paddle is at ${t.q('u').style.left || 'nowhere'}.`);
      await t.move('.field', 80); need(Math.abs(parseFloat(t.q('u').style.left) - 80) < 2, `I moved to 80% and the paddle is at ${t.q('u').style.left}.`);
    }],
    ['Catching two stars scores 2', async t => { for (let i = 0; i < 2; i++) await land(t, star => star); need(number(t.q('b')) === 2, `I caught two stars and the score says “${t.q('b').textContent}”.`); }],
    ['Missing one takes the score back to 0', async t => {
      await land(t, star => star); need(number(t.q('b')) === 1, `I caught one star and the score says “${t.q('b').textContent}”.`);
      await land(t, star => (star + 50) % 100); need(number(t.q('b')) === 0, `I missed a star and the score says “${t.q('b').textContent}”.`);
    }],
    ['The game stops when it goes away', async t => { t.unmount(); need(t.pending() === 0, 'I removed the game and its timer kept running.'); }],
  ],
},
];

// Plays one star: puts the paddle where `aim` says, then waits for the star to land and the next to begin.
async function land(t, aim) {
  await t.move('.field', aim(parseFloat(t.q('i').style.left)));
  let last = parseFloat(t.q('i').style.top);
  for (let k = 0; k < 400; k++) {
    await t.wait(16);
    const now = parseFloat(t.q('i').style.top);
    if (now < last) return;
    last = now;
  }
  throw new Error('I waited more than six seconds and the star never landed.');
}
}
