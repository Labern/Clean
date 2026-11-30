# Parser

Owner's description: "Converts unnecessarily ugly PDFs into beautifully formatted PDFs/HTML that you can open in an
IDE and interact with: a dual focus on typography and syntax highlighting." Built 30 Nov 2026 for A Tour of C++.

- One file, `parser.py` (Python 3, PyMuPDF + Pygments + clang-format). `parser book.pdf` is the whole interface;
  flags in README. `install` puts `parser` on the PATH.
- Owner's rules: one book page = one output page (cross-reference with the printed book); text in DM Sans (Avenir-like,
  not Avenir), justified, line height 1.5; code exactly like VS Code (GitHub Light/Dark, line numbers, bracket
  colours); spacing via clang-format is top priority (`i=0` is unacceptable); rounded code boxes; inline code on tags;
  small icon-style open tags; Light + Dark editions; the EMC style copies Effective Modern C++ (fonts lifted from
  the user's own copy at run time, never committed).
- Never ship or commit book content. Test renders of a few pages are fine locally.
- On the homepage (paradoxica-hub) under Free software as "Parser".

## Later (owner, 30 Nov 2026)
- Let people tweak the line height, the fonts and similar settings (flags first, maybe a settings page).
