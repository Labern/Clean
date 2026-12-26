# React()

A course on React: read an idea, type the code, run it in real React, get it checked. Thirteen lessons and a blank page.

- Page: https://claude.ai/artifact/EFNnqHAoML5G9AmjH56yJo (private). It saves each lesson to its own database at `work/<lesson id>`
  as `{code, passed, good, last, at}`, so Claude can read what was typed and walk through it.
- `steps.js`: the lessons, their notes and their checks. The listing in a lesson is also its test.
- `engine.js`: compiles with Babel, runs, and checks by clicking, typing and moving time by hand.
- `app.js`, `style.css`, `index.html`: the page. OrderBook look.
- `react.js`: React 19.3.1 (development build, so its warnings show) bundled with esbuild. `babel.js`: @babel/standalone 7.26.4.
- Test: `PW=<folder with node_modules/playwright-core> node tests/journey.mjs chromium` and the same with `webkit`.
  Every listing must pass, every cheat must fail at the right check, and every lesson is typed by keyboard.
