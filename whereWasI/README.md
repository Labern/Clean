<p align="center"><img src="assets/icon.png" width="96" alt="WhereWasI icon"></p>

<h1 align="center">WhereWasI</h1>

<p align="center"><b>Close an app. Open it again. It's exactly where you left it.</b><br>
Position, size, monitor and maximised state, for every app: Chrome, Edge, Firefox, Brave, Word, Excel, File Explorer, Notepad and the rest.</p>

<p align="center">
  <a href="https://github.com/Labern/Clean/raw/master/whereWasI/download/WhereWasI-Setup.exe"><b>⬇ Download WhereWasI for Windows (Setup.exe)</b></a><br>
  <sub>Windows 10 / 11 · free · under 1 MB · no admin rights needed</sub>
</p>

---

## Install (1 minute)

1. **Download** using the link above.
   - If your browser says the file "isn't commonly downloaded", choose **Keep** (Edge: **…** → **Keep** → **Keep anyway**).
2. **Run `WhereWasI-Setup.exe`.**
   - Windows may show a blue **"Windows protected your PC"** box. That's because this test build isn't code-signed yet. Click **More info** → **Run anyway**.
3. Click **Next**, then **Finish**, leaving **Start WhereWasI now** ticked.
4. A window opens with the instructions and a one-minute test. The app now lives in the **system tray**, by the clock. Click **^** if you can't see it.

It starts with Windows automatically from now on.

## Test it

1. Open any app, such as Chrome.
2. Drag the window somewhere obvious and resize it. Put it on your second monitor if you have one.
3. **Close** the app.
4. **Open it again.** Within about a second it jumps back to exactly that spot.

Then try these:

- **Maximise** a window on monitor 2, close it, then reopen it.
- **Snap** a window to half the screen (Win + ←), close it, then reopen it.
- Open **two Word documents** side by side, close both, then reopen each one. Each goes back to its own place.
- **Restart the PC**, then open your apps.

> The window first appears where the app puts it, then moves into place a split second later. That's expected: Windows doesn't let any tool choose where another app's window opens.

## Feedback

Right-click the tray icon → **Send feedback…**

This opens a GitHub feedback form that already includes your Windows version, along with the folder containing `log.txt`. If something went wrong, drag `log.txt` into the form. The log only contains app names, window titles and positions.

You can also [open an issue](https://github.com/Labern/Clean/issues/new?title=WhereWasI%20feedback%3A%20) directly.

## Tray menu

| Item | What it does |
|---|---|
| **Pause restoring** | Stops moving windows; it still keeps remembering them |
| **Start with Windows** | On by default |
| **How it works / test steps…** | Shows the instructions again |
| **Send feedback…** | See above |
| **Leave some apps alone (ignore list)…** | Opens a text file: put one app per line (e.g. `spotify.exe`), then save |
| **Open data folder** | `%LOCALAPPDATA%\WhereWasI`: `positions.json`, `log.txt`, `ignore.txt` |
| **Forget all saved positions…** | Clears everything it has saved |
| **Quit** | Exits until next login, or until you start it from the Start menu |

## Known limits (v0.1)

- **Apps running as administrator** (e.g. Task Manager, admin terminals) can't be moved. Windows blocks it.
- **Virtual desktops:** windows go back to their position, but not to a different virtual desktop.
- **Full-screen games** are left alone.
- **Inside the app:** this version restores the window itself. It doesn't restore tabs, scroll position or which page of a document you were on. Browsers can reopen their own tabs: in Chrome, go to **Settings → On start-up → Continue where you left off**.
- **Apps with several windows** (several Chrome windows, several Word docs) are matched by window title first, then by most recently closed.

## Uninstall

Go to **Settings → Apps → Installed apps → WhereWasI → Uninstall**. It asks whether to delete your saved positions too.

---

<details>
<summary><b>How it works (for developers)</b></summary>

- Written in Rust with `windows-sys`: a single ~400 KB exe with no runtime dependencies. Per-monitor-v2 DPI aware.
- `SetWinEventHook` (out-of-context) watches window show, destroy, move and name events.
- Each top-level, captioned, unowned window is tracked from the moment it's shown. Its last `WINDOWPLACEMENT` is updated as it moves. Snapped windows store their on-screen rect, not the pre-snap one.
- When a window is destroyed, its placement goes into a per-app list of closed "slots", keyed by `exe name | window class`. UWP apps are resolved through their `CoreWindow` child.
- When a new window of that app appears, the app waits for it to settle: the title has been stable for 300 ms, after at least 400 ms. It then picks a slot: same title first, otherwise the most recently closed, never one already occupied. It applies the slot with `SetWindowPlacement`, which works in workspace coordinates, so there's no taskbar creep. It re-checks at 0.3, 0.8, 1.6 and 3 s and re-applies if the app moved itself back.
- Windows you are dragging, such as a Chrome tab being torn off into a new window, are never moved.
- Open windows are saved to disk every 2 s, so a crash or power cut loses nothing.

Build it yourself:

```bash
rustup target add x86_64-pc-windows-gnu
sudo apt install mingw-w64 nsis
cargo build --release --target x86_64-pc-windows-gnu
makensis installer/WhereWasI.nsi
```

`cargo test` runs the slot-matching tests on any OS.

</details>

<sub>MIT licensed.</sub>
