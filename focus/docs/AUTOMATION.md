# Focus — automation

Focus can be driven from outside with one command. It asks the Focus that is already running, then exits; it never
starts a second Focus.

```
/Applications/Focus.app/Contents/MacOS/Focus --do start          # start a session (nothing if one is running)
/Applications/Focus.app/Contents/MacOS/Focus --do end            # end it: every app comes back
/Applications/Focus.app/Contents/MacOS/Focus --do toggle         # what the session key does
/Applications/Focus.app/Contents/MacOS/Focus --do mode Writing   # start that mode, or switch to it mid-session
```

Exit status: `0` Focus answered, `1` Focus isn't running or didn't answer within a few seconds, `2` the command
wasn't understood. A mode is found by its name, whatever the capitals.

It takes the same paths as the keys, so the same rules hold: nothing is forced, apps with unsaved work still ask,
a command during Quit All is refused, and Basic's weekly sessions are counted.

## Where to use it

- **Shortcuts:** a "Run Shell Script" action with one of the lines above. In Shortcuts ▸ Automation, "When Work
  Focus turns on" starts a session and "turns off" ends it, so Focus follows the Mac's own Do Not Disturb.
- **Raycast, Alfred, Keyboard Maestro, BetterTouchTool, a Stream Deck:** any "run a shell command" action.
- **A timer:** `sleep 3000; /Applications/Focus.app/Contents/MacOS/Focus --do end` ends the session after 50 minutes.

## How it works

The command posts a notification named `com.labern.focus.command` to the running Focus and waits for its answer.
Each command carries its own id; it is sent up to three times and done once. Focus writes each one to
`~/Library/Logs/Focus.log` as `command: …`.
