---
description: Check any change to restore/ before saying it is done.
---

# Verify a change to Revive

1. Read `restore/CLAUDE.md` if you have not read it in this session.
2. From the repository root, run `node restore/tests/run.mjs`.
3. Show the last line. It must end `0 failed`.
4. If anything failed, fix the cause and go back to step 2.
   Never change a calibrated constant to make a test pass.
5. If the failure taught something new, add an entry to `LESSONS.md`.
