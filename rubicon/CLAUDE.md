# Rubicon GPS

**Automatic and daily, not a CLI tool (Labern, 2026-12-18: "It has to be automatic, daily. Not to CLI.").**
launchd `uk.paradoxica.rubicon` runs `rubicon.py daily` at 08:00. It gathers the snapshot, then a headless
`claude -p` (his Claude login, no API key) writes the brief, `rubicon.py render` turns it into an email
(black, Graphik/Canela), and Gmail sends it to labern@paradoxica.co.uk. Its subject is `[RUBICON] <day> | <next move>`.
launchd can't read ~/Desktop, so it runs a COPY at ~/.claude/scripts/rubicon/rubicon.py, and the local
scan falls back to ultra's saved status.json. **Re-run ./install.sh after every edit.** Logs are in
`~/Library/Application Support/Rubicon/daily.log`. To test the real path: `launchctl kickstart gui/$(id -u)/uk.paradoxica.rubicon`.
Headless runs have Gmail but NOT the artifacts tools, so the delivery is email, not a page.

On demand, the command `rubicon` reads Claude Code chats on this Mac, GitHub (`gh`), paradoxica.co.uk and the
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
