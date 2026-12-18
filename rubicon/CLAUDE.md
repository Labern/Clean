# Rubicon GPS

One command, `rubicon`, reads Claude Code chats on this Mac, GitHub (`gh`), paradoxica.co.uk and the
`ultra --json --no-fetch` scan. It then asks Claude Opus 5.5 to turn all of that into one reply:
NEXT MOVE / IN FLIGHT / NEEDS YOU / LIVE / SINCE LAST TIME.

- `rubicon.py` is the whole tool (stdlib + `anthropic`). `./install.sh` makes the venv (`.venv.nosync`) and
  `~/.local/bin/rubicon`.
- `rubicon --dry` gathers without calling the API, at no cost. Use it to check the sources. `rubicon --last` reprints.
- State lives in `~/Library/Application Support/Rubicon/` (latest.md, history/, last-context.json), never
  in this repo. This folder is in the public Clean repo, so no chat content or keys ever go here.
- Auth: `ant auth login` or `ANTHROPIC_API_KEY`. The SDK raises TypeError (not AuthenticationError) when
  nothing is set, and rubicon catches both.
- Blind spots: claude.ai web/phone chats and cloud sessions have no local copy, so the snapshot says so.
- Skill bodies and continuation summaries are filtered out of "what he asked" (`isMeta`, prefixes).

Use sub-agents for wide investigations (new sources, prompt tuning across many runs).
Standing rules: hit stop in any animation; graphs scrub with a haptic (see ~/.claude/CLAUDE.md).
