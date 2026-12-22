shell: /bin/bash -e {0}
##[endgroup]
Focus tests — quick
1. Build — skipped, using the Focus.app that is here
2. Menu, settings, history, shortcuts
  PASS  4. corrupted / odd saved settings
  PASS  9. session history is capped at 12
  PASS  18. submenus keep their own items when they open (Settings must not become a copy of the menu)
  PASS  23. shortcuts: switching registers the new keys at once; the defaults are ⌘⇧F (session), ⌘⇧E (desktop app), ⌥⇧E (menu)
  PASS  24. animation speed: Normal is the default and keeps the original timing; Slow/Fast change only the holds
  PASS  32. icon picker: hovering a design plays it back and forth (rest → in session with hit stop → back); leaving stops it; 21 designs
  PASS  33. colour schemes: the Evangelion pairs are listed by name; a user can save, pick and delete their own; the originals stay
  PASS  34. the menu has no state line; its first row is Quit, at the top right
  PASS  35. modes: suggestions use only installed apps (Web Only = the default browser); adding one makes a real mode and it leaves the list; a mode's apps can be added and removed; Temporarily Closed wording
  PASS  36. mode shortcuts: each new mode takes the next number; a digit belongs to one mode; the row shows it; the modifier is a Setting; a self-test never takes the keys; ⌘⇧ gives four: 1, 2, 3, 4; macOS's screenshot keys are read, not changed
  PASS  38. app rows: hovering shows + (will add) or × (will remove); after 2.5 s a popup says exactly what a click does
  PASS  39. naming is inline (no popups): new mode, rename mode, rename session, save as mode; the menu bar shows the session's name, or only the icon if turned off
  PASS  40. the menu bar always names the session: its name, else the mode it matches, else Focus
  PASS  41. organised: Tools headings; Settings ▸ Behaviour; Create New Mode first; unnamed modes are numbered; right-click edit menu; column headings; headings share one size
  PASS  42. clicking Usage cycles the app list: as listed → most memory first → most used first → back
  PASS  43. Settings ▸ Appearance ▸ Headings: Minimalist (names only), Normal (as now), Verbose (a sentence under each)
  PASS  45. Settings ▸ Appearance ▸ Light or Dark: Dark is standard and unchanged (#1F1F21); Light is optional
  PASS  46. the dark look is on every menu, submenu and drawn row as soon as the menu is built (never light ink on the dark ground)
  PASS  48. the mode builder keeps a half-typed name if its menu closes; cleared once the mode is made
  PASS  26. icon designs: Default (the website's mark) is the default, Original is still offered; every design draws at rest and focused, in the user's colours; the picker is in Appearance
  PASS  27. modes plumbing: stable ids, add (by id and by dragged .app), dedupe, reorder, remove, rename, delete, migration
  PASS  28. a live session: no banner and no state line at the top; the button says End Session
  PASS  29. switching and hide-instead-of-quit settings; the Fewer icon
  PASS  51. the app list is 'Choose Your Apps for Next Session' before a session and 'Apps in Session' only during one (menu and window)
  PASS  16. menu speed with every process on the Mac
  PASS  53. commands from outside (Focus --do): understood, a repeat runs once, an unknown mode or verb does nothing
2b. Super Smart Search
  PASS  201. SSS: a word finds its window
  PASS  202. SSS: a typo still finds it
  PASS  203. SSS: the start of a word is enough
  PASS  204. SSS: words in any order, across name, app and address
  PASS  205. SSS: a site's name finds a tab whose title doesn't say it
  PASS  206. SSS: accents don't matter
  PASS  207. SSS: initials work
  PASS  208. SSS: nonsense finds nothing
  PASS  209. SSS: nothing typed lists everything, most recent first
  PASS  210. SSS: an app's name lists all of its tabs
  PASS  211. SSS: a browser's answer becomes its tabs, the current one ranked with its window
  PASS  215. SSS: a window's name drops its app's name from the end
  PASS  214. SSS: every installed browser understands its tab scripts
  PASS  212. SSS: one answer in the pill and nothing under it; ↓ lists the rest (dark look)
  PASS  213. SSS: one answer in the pill and nothing under it; ↓ lists the rest (light look)
  PASS  216. SSS: one answer; Tab brings the next; ↓ lists all, ↑ closes; Return goes; the lens fills as it narrows
  PASS  218. SSS: a word inside a page finds it; the name of a page still comes first
  PASS  219. SSS: page scripts compile for every installed browser
  PASS  220. SSS: on Basic its page is locked, with Upgrade to Pro; on Pro it is open
  PASS  221. SSS: two tabs with the same name are told apart
  PASS  222. SSS: the mark alone for a moment, then a search bar without a key pressed
  PASS  223. SSS: an app's own name finds the app, before tabs that mention it
  PASS  224. SSS: of things that all say the word, the one most about it comes first
  PASS  225. SSS: a window's suggested name is a short summary, then each tab, five at most
  PASS  226. SSS: a window's name finds its tabs; a tab's own name still wins
  PASS  227. SSS: ⌘R names the chosen thing's window (Return gives it, Esc backs out)
  PASS  228. SSS: ⌘A, ⌘C, ⌘V, ⌘Z and ⇧⌘Z work in the bar as in any text box
  PASS  229. SSS: Open Anything is off by default and, off, finds only what's open
  PASS  230. SSS: Open Anything: an open thing beats a closed one; an app, a file, a setting, and the web last
  PASS  231. SSS: the bar says Found for what's open and Open for what it will open
  PASS  232. SSS: every System Settings pane it offers has an address macOS can open
  PASS  217. SSS: its mark draws for the menu

58 passed, 0 failed — 42s. Report: focus/docs/TEST-REPORT.md
——— report
# Focus — test report

**quick** run · version 0.32.0 · 2026-12-22 01:25 · 42s · **58 passed, 0 failed**

| Result | Check | Detail |
|---|---|---|
| PASS | 4. corrupted / odd saved settings | menu built with 19 items; session state reset to false |
| PASS | 9. session history is capped at 12 | 12 kept of 15 |
| PASS | 18. submenus keep their own items when they open (Settings must not become a copy of the menu) | Settings, Tools, Past sessions unchanged on open |
| PASS | 23. shortcuts: switching registers the new keys at once; the defaults are ⌘⇧F (session), ⌘⇧E (desktop app), ⌥⇧E (menu) | defaults ⌘⇧F / ⌘⇧E app / ⌥⇧E menu: true; ⌃⇧F registered live: true; ticked in the menu: true |
| PASS | 24. animation speed: Normal is the default and keeps the original timing; Slow/Fast change only the holds | default Normal with hold 0.24 s / 0.02 s: true; slow longer: true; fast shorter: true; Appearance has Icon Colour: true and the dial: true |
| PASS | 32. icon picker: hovering a design plays it back and forth (rest → in session with hit stop → back); leaving stops it; 21 designs | starts: true; landing t=1.0 scale=1.119999999925642; rest t=0.0; returning t=0.5555555555555557; stops: true; designs: 21 |
| PASS | 33. colour schemes: the Evangelion pairs are listed by name; a user can save, pick and delete their own; the originals stay | Evangelion listed: true; originals kept: true; saved scheme listed: true; picking it applies it: true; ⌥ delete: true; deleted: true |
| PASS | 34. the menu has no state line; its first row is Quit, at the top right | first row is Quit: 'Quit' |
| PASS | 35. modes: suggestions use only installed apps (Web Only = the default browser); adding one makes a real mode and it leaves the list; a mode's apps can be added and removed; Temporarily Closed wording | suggestions ["Coding: Xcode_26.6, Terminal, Safari", "Web Only: Safari", "Calls: FaceTime, Notes"]; Web Only = default browser: true; all apps installed: true; added as a mode: true, then leaves the list: true; add/remove apps: true; mode menu has app rows + Add App: true |
| PASS | 36. mode shortcuts: each new mode takes the next number; a digit belongs to one mode; the row shows it; the modifier is a Setting; a self-test never takes the keys; ⌘⇧ gives four: 1, 2, 3, 4; macOS's screenshot keys are read, not changed | numbered 1, 2 as created: true; set: true; digit moves: true; row shows ⌘⇧1: true; picker: true; modifier in Settings: true; test took no keys: true; None clears: true; only ⌘⇧1–4 (got [1, 2, 3, 4]): true; ⌘⇧6 refused: true; old ⌘⇧9 moves to ⌘⇧1: true; screenshot keys read (default/off/rebound): true/true/true |
| PASS | 38. app rows: hovering shows + (will add) or × (will remove); after 2.5 s a popup says exactly what a click does | add: 'Click to add Chrome to your session.'; remove: 'Click to remove Chrome from your session.'; mode: 'Click to add Chrome to this mode.'; no popup where nothing is added: true; delay 2.5 s; popup shows: true |
| PASS | 39. naming is inline (no popups): new mode, rename mode, rename session, save as mode; the menu bar shows the session's name, or only the icon if turned off | new mode inline: true; rename inline: true; no Rename…/New Mode… popups: true; menu bar ' AI': true; icon only when off: true; past session has 2 inline fields: true; session rename: true, menu bar follows: true; clears after: true |
| PASS | 40. the menu bar always names the session: its name, else the mode it matches, else Focus | matches mode → ' AI': true; no match → ' Focus': true; own name wins: true |
| PASS | 41. organised: Tools headings; Settings ▸ Behaviour; Create New Mode first; unnamed modes are numbered; right-click edit menu; column headings; headings share one size | unnamed → Mode 1 on ⌘⇧1: true; Tools headings: true; Appearance, Shortcuts, Behaviour: true; Behaviour holds the three: true, moved out of Settings: true; Create New Mode under the modes, Add New Mode in Edit Modes, lock rows inert: true; right-click edit menu: true; column headings: true; standard macOS headings + name styles: true |
| PASS | 42. clicking Usage cycles the app list: as listed → most memory first → most used first → back | as listed: true; most used first: true; cycles 1, 2, 0: true; Usage is clickable: true |
| PASS | 43. Settings ▸ Appearance ▸ Headings: Minimalist (names only), Normal (as now), Verbose (a sentence under each) | in a session, Verbose explains both lists (Normal doesn't): true; minimalist: true; normal unchanged: true; verbose adds three explanations: true; picker, Normal ticked: true |
| PASS | 45. Settings ▸ Appearance ▸ Light or Dark: Dark is standard and unchanged (#1F1F21); Light is optional | dark is the standard, #1F1F21: true; picker, Dark ticked: true; light look when chosen: true |
| PASS | 46. the dark look is on every menu, submenu and drawn row as soon as the menu is built (never light ink on the dark ground) | 20 menus and 27 drawn rows all dark at build: true; light look consistent when chosen: true |
| PASS | 48. the mode builder keeps a half-typed name if its menu closes; cleared once the mode is made | half-typed name survives the menu closing: true; cleared after creating: true |
| PASS | 26. icon designs: Default (the website's mark) is the default, Original is still offered; every design draws at rest and focused, in the user's colours; the picker is in Appearance | Default is the default, Original offered: true; designs that drew nothing: none; choice saved: true; picker in Appearance: true |
| PASS | 27. modes plumbing: stable ids, add (by id and by dragged .app), dedupe, reorder, remove, rename, delete, migration | migration true · create+dedupe true · dragged .app true · no duplicates true · reorder true · remove+rename true · found by id true · delete true |
| PASS | 28. a live session: no banner and no state line at the top; the button says End Session | first line 'Quit', no banner or state line: true; button 'End Session' |
| PASS | 29. switching and hide-instead-of-quit settings; the Fewer icon | careful unless chosen: true; menu ticks Careful: true; per-app hide rows: true; Fewer icon: true |
| PASS | 51. the app list is 'Choose Your Apps for Next Session' before a session and 'Apps in Session' only during one (menu and window) | before: 'Choose Your Apps for Next Session'; during: 'Apps in Session' |
| PASS | 16. menu speed with every process on the Mac | 45 ms per menu open |
| PASS | 53. commands from outside (Focus --do): understood, a repeat runs once, an unknown mode or verb does nothing | unknown mode false, unknown verb false, no id false, end true, the repeat false, in session false |
| PASS | 201. SSS: a word finds its window | Budget November.numbers |
| PASS | 202. SSS: a typo still finds it | invioce → Invoice INV-2041 – Stripe Dashboard; screnplay → Screenplay draft 4.pdf |
| PASS | 203. SSS: the start of a word is enough | kit → Kitten weights 2026; down → Downloads |
| PASS | 204. SSS: words in any order, across name, app and address | stripe inv → Invoice INV-2041 – Stripe Dashboard; clean pull → Pull requests · Labern/Clean |
| PASS | 205. SSS: a site's name finds a tab whose title doesn't say it | github → Pull requests · Labern/Clean; bbc → Weather for London |
| PASS | 206. SSS: accents don't matter | Café menu ideas – Google Docs |
| PASS | 207. SSS: initials work | sd → Invoice INV-2041 – Stripe Dashboard |
| PASS | 208. SSS: nonsense finds nothing | 0 results |
| PASS | 209. SSS: nothing typed lists everything, most recent first | 13 of 13 |
| PASS | 210. SSS: an app's name lists all of its tabs | 7 for “chrome” |
| PASS | 211. SSS: a browser's answer becomes its tabs, the current one ranked with its window | 3 tabs; orders [24, 4, 5] |
| PASS | 215. SSS: a window's name drops its app's name from the end | Inbox |
| PASS | 214. SSS: every installed browser understands its tab scripts | Chrome, edgemac, Safari |
| PASS | 212. SSS: one answer in the pill and nothing under it; ↓ lists the rest (dark look) | in the pill: 51 idle, 334 with an answer; under it: 0 with an answer, 1025 after ↓ |
| PASS | 213. SSS: one answer in the pill and nothing under it; ↓ lists the rest (light look) | in the pill: 51 idle, 334 with an answer; under it: 0 with an answer, 1025 after ↓ |
| PASS | 216. SSS: one answer; Tab brings the next; ↓ lists all, ↑ closes; Return goes; the lens fills as it narrows | one answer true; chosen 0 then 1; listed true; closed true; went to ["Focus — sss.swift"]; lens 0.0 → 0.4 → 1.0 |
| PASS | 218. SSS: a word inside a page finds it; the name of a page still comes first | paypal → Checkout — Paradoxica · “…ay · Google Pay · PayPal Early adopter code applie…”; with a tab named PayPal: PayPal: Summary first |
| PASS | 219. SSS: page scripts compile for every installed browser | Chrome, edgemac, Safari |
| PASS | 220. SSS: on Basic its page is locked, with Upgrade to Pro; on Pro it is open | bright samples where the unlock line sits: Basic 1971, Pro 408 |
| PASS | 221. SSS: two tabs with the same name are told apart | by address: ["Advanced DNS", "Account › Login"]; by heading: ["paradoxica.co.uk", "Log in"] |
| PASS | 222. SSS: the mark alone for a moment, then a search bar without a key pressed | the pill is 84 pt across with the mark alone, 381 pt as a search bar, after 0.5 s |
| PASS | 223. SSS: an app's own name finds the app, before tabs that mention it | paradox → a:2; parad lists 3; brand → t:1 |
| PASS | 224. SSS: of things that all say the word, the one most about it comes first | paradox → ["brand", "news", "shop"]; paradox lockup → brand |
| PASS | 225. SSS: a window's suggested name is a short summary, then each tab, five at most | PARADOX | Brand | Shop | Designer | Lockup | Colours | +2 · Github & Stripe | Pull requests | Invoice INV-2041 |
| PASS | 226. SSS: a window's name finds its tabs; a tab's own name still wins | clients → ["c:1", "c:2"]; shop → c:2 |
| PASS | 227. SSS: ⌘R names the chosen thing's window (Return gives it, Esc backs out) | suggested “PARADOX | Brand | Shop | Designer | Lockup | Colours | +2”; given ["7:Brand work"] |
| PASS | 228. SSS: ⌘A, ⌘C, ⌘V, ⌘Z and ⇧⌘Z work in the bar as in any text box | select true, copy true, undo true “”, redo true, paste true, leaves others true |
| PASS | 229. SSS: Open Anything is off by default and, off, finds only what's open | closed things while off: [] |
| PASS | 230. SSS: Open Anything: an open thing beats a closed one; an app, a file, a setting, and the web last | paradox → oban ferry times; calculator → Calculator; wifi → Wi‑Fi; q3 → Q3 Budget.numbers; web → https://www.google.com/search?q=oban%20ferry%20times |
| PASS | 231. SSS: the bar says Found for what's open and Open for what it will open | Found/Open: true |
| PASS | 232. SSS: every System Settings pane it offers has an address macOS can open | 26 panes |
| PASS | 217. SSS: its mark draws for the menu | 18 × 13 |

Quick: `./test.sh` (every major change). Full: `./test.sh full` (when needed).
