# The rules

These are Londaro's rules for anything written for him. Where a line is in quotation marks, it is what he said.
Read all of it before writing. When a rule and a habit disagree, the rule wins.

## The look

- "OrderBook's pdfs are superior in every way." The OrderBook guide is the standard. `build.py` reproduces it.
- "I didn't tell you to add any purple or other colours." Add no colour, ornament or element he did not ask for.
  His brief was white on black.
- An earlier guide in a different look was kept only on sufferance: "the style introduces elements I didn't ask
  for, and I wouldn't accept this if I didn't already know what I was doing."
- Use his real logo, the one in `assets/`. Never draw or invent a graphic for his brand.
- No full stops in titles.
- Before designing anything for him, find the nearest thing of his that he already likes, and match it.

## The reader

- One reader. Write to him as "you".
- He programs and knows many languages. Write at the level of his intellect. Never explain down.
- He reads these guides. "This would not be about typing. This would be about reading — English and code."
- He is usually on his phone. Anything he must open is a link that works there.

## The voice

- Plain English. Technical words only when the subject is technical, and each one explained before it is used.
- No abbreviations in prose unless he uses them himself. Write "pull request", not the two-letter form.
  The build lists every run of capitals it finds so that you can check each one.
- Short paragraphs. One idea each. A short strong sentence beats a long careful one.
- No motivational closers. No "in summary". No praise of him or of the subject. No speeches.
- Never wrap a topic up or announce that it is finished.
- No emojis.
- No false either-or framings. No rhetorical questions.
- Never name a feeling for him, a decision for him, or a history for him that he did not state.
- Never rank or characterise his work.

## The structure

- English first, then code. Never use an idea that has not been explained.
- Never teach through comments in the code.
- Each part builds on the parts before it and on nothing else.
- Every part follows the same order: the idea, the listing or the line he types, line by line, what to watch
  for, where it fits in his work.
- A listing is whole, numbered and valid as shown. A fragment says it is a fragment.
- A member of a class is only ever shown inside its class.
- One-line code stays on one line. A new listing stands alone and is never explained by pointing at an earlier one.

## The examples

- "Examples that I care about, never generic nonsense."
- His: the cats (Misato and Pen Pen are the kittens; Ranni and Big Man are the adults), the Tesla (always his
  2019 Model S Performance), the BMW E92, lap times, the order book, his repositories and the projects in them.
- "Throughout, show me where concepts are used in a Tesla, a plane, and a game engine." Use these three for
  programming topics. For other topics, choose three places that are his: in Clean, from his phone, with the Mac
  closed was right for a guide about Claude Code.
- "Suggest places I might use them and why certain huge apps/software use them."
- If nothing of his fits, use plain numbers. Never placeholders.
- Never invent a detail about his things. If you have not seen it in the repository or been told it, leave it out.

## The facts

- "Don't ever make stuff up." No figure, date, version, name or behaviour that was not read in a source today.
- Verify, then state. Never answer from one source or from memory when it can be checked.
- Every section ends with `@sources` naming what backs it. `@sources own` is for sections that hold only his own
  facts and plain reasoning.
- Say exactly what the source says, with the verb it supports. A hope is not a prediction. "Can" is not "does".
- No claim with "only", "never", "cannot" or "not available" unless a search aimed at that claim confirmed it.
- Never lift a figure from one method or product in a source and apply it to another.
- Where sources disagree or have changed, say which is newer and give the date you read it.
- What a company's private code does is not known. Describe published rules and public documentation, and say
  that no company code is shown.
- If something could not be checked, say so on the page, in fine print, next to the thing.

## The code

- Allman braces: every opening brace on its own line.
- Spaces around operators. `new int [n]` is written with the space.
- Every library name written in full with `std::`. Never `using namespace`.
- Includes in alphabetical order, each with a comment saying what it provides.
- Member initialiser lists with the comma first.
- No ternaries.
- Names read as English.
- An operator function has its return type on a line of its own.
- Comments start with a capital letter: `// Text size`, not `// text size`.
- Spacing follows the language's real rules. Never blanket-space symbols.

## The brand

- The company is "★★★★★ × PARADOX" or "PARADOXICA Ltd." Never "PARADOX" alone. Never call it a trading name.
- In published things the name carries the trademark sign: ★★★★★ × PARADOX™.

## Delivery

- Guides live in the Clean repository and are clickable on GitHub: source on `master`, the PDF on `gh-pages`.
- After publishing, show the link. Check that the live link returns the new file before calling it live.
- Every reply about a guide ends with the links to that guide and nothing else.
- When he corrects something, fix it, and write the correction down as a rule so it is not made twice:
  in `LESSONS.md` if it is about building, in this file if it is about writing.

## Before sending: read the draft against this list

1. Is there any sentence he would call filler? Cut it.
2. Is there any idea used before it is explained? Move the explanation up.
3. Is there any example that is not his? Replace it.
4. Is there any fact without a source under its section? Find the source or cut the fact.
5. Is there any place that tells him how he feels, what he decided or what his work is like? Cut it.
6. Does every page of the PDF look right when you look at it? Look.
