# Claude New Window

A tiny personal helper (Labern's Mac only, never published) that gives the
Claude desktop app a **⇧⌘N** shortcut for File → "New Session in New Window".

No UI at all: no Dock icon, no menu bar item, no windows. It registers ⇧⌘N
only while Claude is the frontmost app (every other app keeps its own ⇧⌘N),
presses the menu item through the Accessibility API, and puts the new window
where you last left one (right half of the screen the first time, extra
windows cascade 30 pt).

## Build and install

```bash
./build.sh
```

Builds in `$TMPDIR`, signs (Developer ID if present, else ad hoc), installs
`~/Applications/Claude New Window.app`, and loads the LaunchAgent
`~/Library/LaunchAgents/com.labern.claude-new-window.plist` so it starts at login.

## Accessibility (once)

The first time you press ⇧⌘N in Claude, macOS asks to allow
"Claude New Window" under System Settings → Privacy & Security →
Accessibility. Grant it, then press ⇧⌘N again. A rebuild with a different
signing identity may need the grant again.

## Uninstall

```bash
./build.sh --uninstall
```
