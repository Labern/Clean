<p align="center"><img src="assets/icon.png" width="96" alt="WhereWasI icon"></p>

<h1 align="center">WhereWasI</h1>

<p align="center"><b>Close an app. Open it again. It's exactly as you left it.</b><br>
Your tabs, the page you were on, your documents, and the window's position, size and monitor.</p>

<p align="center">
  <a href="https://github.com/Labern/labern.github.io/raw/master/Clean/whereWasI/download/WhereWasI-Setup.exe"><b>⬇ Download WhereWasI for Windows (Setup.exe)</b></a><br>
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

## What comes back

Close an app with its **X**, as normal. When you open it again:

| App | What comes back |
|---|---|
| **Chrome, Edge, Brave, Vivaldi, Opera** | All your tabs and windows |
| **Firefox** | All your tabs and windows |
| **Microsoft Store** | The app page you were on (e.g. ChatGPT), not the home page |
| **Word, Excel, PowerPoint** | The documents you had open |
| **File Explorer** | The folder you were in |
| **Every app** | Position, size, monitor, maximised or snapped |

## Test it

1. Open **Chrome, Edge or Firefox** with a few tabs. Move the window somewhere obvious.
2. **Close** it with the X.
3. **Open it again** from the taskbar or Start menu. The tabs come back, in the same place.
4. Open the **Microsoft Store** on any app's page. Close the Store, then reopen it. It goes back to that page.
5. Open a saved **Word** document, close Word, then reopen Word from the Start menu. The document reopens.

Then try these:

- **Maximise** a window on monitor 2, close it, then reopen it.
- **Snap** a window to half the screen (Win + ←), close it, then reopen it.
- **Restart the PC**, then open your apps.

> Browsers may show a blank New Tab for a moment before your tabs come back, and windows may appear where the app puts them for a split second before moving into place. Both are expected: Windows doesn't let another program decide what an app opens with, so WhereWasI steps in the moment it appears.

## Feedback

Right-click the tray icon → **Send feedback…**

This opens a GitHub feedback form that already includes your Windows version, along with the folder containing `log.txt`. If something went wrong, drag `log.txt` into the form. The log only contains app names, window titles and positions.

You can also [open an issue](https://github.com/Labern/labern.github.io/issues/new?title=WhereWasI%20feedback%3A%20) directly.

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

## Known limits (v0.2)

- **Apps running as administrator** (e.g. Task Manager, admin terminals) can't be moved. Windows blocks it.
- **Virtual desktops:** windows go back to their position, but not to a different virtual desktop.
- **Full-screen games** are left alone.
- **Inside other apps:** contents come back for the apps in the table above. For other apps, the window comes back to its place; what's inside depends on the app (many, like Notepad, restore themselves).
- **Firefox:** WhereWasI turns on Firefox's own **Open previous windows and tabs** setting, and keeps it on.
- **Word, Excel, PowerPoint:** only saved documents can be reopened (not a new, never-saved "Document1").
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
- Contents (`src/restore.rs`), per app, using each app's own front door:
  - **Store:** a background thread reads the Store window through UI Automation, works out the product page (title above the Get button, plus ratings/screenshots), and looks up its Store id with the same catalogue service `winget` uses. On a fresh reopen it opens `ms-windows-store://pdp/?productid=<id>`.
  - **Chromium browsers:** when the browser was fully closed with real pages and comes back on a blank New Tab, it sends the browser's own "reopen closed window" (Ctrl+Shift+T), then closes the leftover blank window.
  - **Firefox:** `user_pref("browser.startup.page", 3)` in each profile's `user.js`.
  - **File Explorer:** the folder of each window is read through Shell.Application's window list; a fresh window that opens on Home is navigated back to the last closed folder.
  - **Office:** document names from the title bar are matched to full paths in Office's own recent-files list (registry), and reopened when the app comes back on its start screen.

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
