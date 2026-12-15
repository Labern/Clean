//! Restoring what was *in* a window, not just where it was.
//!
//! Windows has no general way to read or set another app's internal state,
//! so each app family gets its own adapter that uses the app's own front door:
//!
//! - Microsoft Store: while it is open, read the product page through UI
//!   Automation (the accessibility interface) and look up its Store id. On a
//!   fresh reopen, open `ms-windows-store://pdp/?productid=<id>`.
//! - Firefox: switch on its own "Open previous windows and tabs" (user.js).
//! - Chrome / Edge / Brave / Vivaldi / Opera: when the browser was fully
//!   closed and comes back on a blank New Tab, trigger its own "reopen closed
//!   window" (Ctrl+Shift+T), then close the leftover blank window.
//! - Word / Excel / PowerPoint: remember which documents were open when the
//!   app closed and reopen them when it comes back on its start screen.

use crate::content::{
    is_blank_browser_title, office_doc_from_title, path_from_mru_value, path_matches_doc,
    product_id_from_search, store_page_from_ui, OfficeApp, StorePage, UiItem, UiKind, CHROMIUM_EXES,
};
use crate::win::{data_dir, log, shell_open, title, w};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::ptr::null_mut;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use windows_sys::Win32::Foundation::*;
use windows_sys::Win32::Networking::WinHttp::*;
use windows_sys::Win32::System::Registry::*;
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{
    SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, KEYBDINPUT, KEYEVENTF_KEYUP, VIRTUAL_KEY, VK_CONTROL,
    VK_MENU, VK_SHIFT,
};
use windows_sys::Win32::UI::WindowsAndMessaging::*;

pub const STORE_EXE: &str = "winstore.app.exe";
const FIREFOX_EXE: &str = "firefox.exe";
const EXPLORER_EXE: &str = "explorer.exe";

/// What is kept on disk (content.json).
#[derive(Default, Serialize, Deserialize)]
struct Saved {
    /// Product page the Store was showing when it closed (None = home etc.).
    #[serde(default)]
    store: Option<StorePage>,
    /// Browser exe -> it was fully closed with real pages open.
    #[serde(default)]
    browsers_closed: HashSet<String>,
    /// Office exe -> documents (paths or URLs) open when it closed.
    #[serde(default)]
    office: HashMap<String, Vec<String>>,
    /// Store product name -> Store id.
    #[serde(default)]
    store_ids: HashMap<String, String>,
    /// Folder the last File Explorer window showed when it closed.
    #[serde(default)]
    explorer: Option<String>,
}

/// Latest reading of a Store window, from the worker thread.
#[derive(Clone)]
struct StoreObs {
    page: Option<StorePage>,
    at: Instant,
    /// How many readings in a row gave this same answer.
    repeats: u32,
}

#[derive(Default)]
struct Shared {
    /// Store windows to read (HWND as isize).
    targets: Vec<isize>,
    obs: HashMap<isize, StoreObs>,
    ids: HashMap<String, String>,
    /// File Explorer windows to watch, their folder (URL; "" = Home), and
    /// navigation requests for the worker to carry out.
    explorer_targets: Vec<isize>,
    explorer_urls: HashMap<isize, String>,
    navigate: Vec<(isize, String)>,
}

enum JobKind {
    /// Bring back a Chromium browser's last session.
    Chromium { sent: Option<Instant>, others_before: HashSet<isize>, seen_new: Option<Instant> },
    /// Close an Office start screen once the reopened documents are up.
    OfficeStart { opened_at: Instant },
    /// Send a fresh File Explorer window (on Home) back to its folder.
    ExplorerNav { url: String },
}

struct Job {
    hwnd: HWND,
    exe: String,
    started: Instant,
    kind: JobKind,
}

pub struct Content {
    saved: Saved,
    dirty: bool,
    shared: Arc<Mutex<Shared>>,
    jobs: Vec<Job>,
    /// Windows we closed ourselves (leftover blank ones): not remembered.
    pub discard: HashSet<isize>,
    /// Exe -> until when its new windows are left where the app puts them.
    hands_off_until: HashMap<String, Instant>,
    /// Store: readings older than this are ignored (just reopened / navigating).
    store_accept_after: Instant,
    /// Office documents closed recently: (exe, path, when).
    office_recent: Vec<(String, String, Instant)>,
    last_firefox_check: Option<Instant>,
    /// Last folder seen in each File Explorer window (kept after it closes).
    explorer_seen: HashMap<isize, String>,
}

fn content_path() -> PathBuf {
    data_dir().join("content.json")
}

/// A window as the main engine knows it.
pub struct WinInfo<'a> {
    pub hwnd: HWND,
    pub exe: &'a str,
}

impl Content {
    pub fn new() -> Self {
        let saved: Saved = std::fs::read_to_string(content_path())
            .ok()
            .and_then(|s| serde_json::from_str(&s).ok())
            .unwrap_or_default();
        let shared = Arc::new(Mutex::new(Shared { ids: saved.store_ids.clone(), ..Default::default() }));
        let s2 = shared.clone();
        std::thread::spawn(move || store_worker(s2));
        let c = Content {
            saved,
            dirty: false,
            shared,
            jobs: Vec::new(),
            discard: HashSet::new(),
            hands_off_until: HashMap::new(),
            store_accept_after: Instant::now(),
            office_recent: Vec::new(),
            last_firefox_check: None,
            explorer_seen: HashMap::new(),
        };
        if let Some(p) = &c.saved.store {
            log(&format!("store: last page \"{}\" ({})", p.title, p.product_id));
        }
        c
    }

    pub fn save(&mut self) {
        if let Ok(sh) = self.shared.lock() {
            if sh.ids.len() != self.saved.store_ids.len() {
                self.saved.store_ids = sh.ids.clone();
                self.dirty = true;
            }
        }
        if !self.dirty {
            return;
        }
        if let Ok(b) = serde_json::to_vec_pretty(&self.saved) {
            let tmp = data_dir().join("content.json.tmp");
            if std::fs::write(&tmp, b).is_ok() {
                let _ = std::fs::rename(&tmp, content_path());
            }
        }
        self.dirty = false;
    }

    /// Should the geometry engine leave this new window where the app put it?
    pub fn hands_off(&self, exe: &str) -> bool {
        self.hands_off_until.get(exe).is_some_and(|t| Instant::now() < *t)
    }

    /// A window has appeared and been identified. `others` are the other
    /// tracked windows (excluding this one).
    pub fn on_window_ready(&mut self, h: HWND, exe: &str, title_now: &str, others: &[WinInfo]) {
        let same_exe_open = others.iter().any(|o| o.exe == exe);
        if exe == FIREFOX_EXE {
            self.check_firefox(true);
        }

        // --- Microsoft Store
        if exe == STORE_EXE && !same_exe_open {
            self.store_accept_after = Instant::now() + Duration::from_secs(4);
            if let Some(p) = self.saved.store.clone() {
                let id = if p.product_id.is_empty() { self.lookup_id(&p) } else { p.product_id.clone() };
                let url = if id.is_empty() {
                    format!("ms-windows-store://search/?query={}", crate::win::url_encode(&p.title))
                } else {
                    format!("ms-windows-store://pdp/?productid={id}")
                };
                log(&format!("store: reopening \"{}\" -> {url}", p.title));
                shell_open(&url, None);
            }
        }

        // --- Chromium browsers
        if CHROMIUM_EXES.contains(&exe) {
            log(&format!("{exe}: window \"{title_now}\"{}", if same_exe_open { "" } else { " (only one)" }));
        }
        if CHROMIUM_EXES.contains(&exe) && !same_exe_open {
            if is_blank_browser_title(title_now) && self.saved.browsers_closed.contains(exe) {
                log(&format!("{exe}: fresh start on a blank tab, bringing back the last session"));
                self.hands_off_until.insert(exe.to_string(), Instant::now() + Duration::from_secs(8));
                self.jobs.push(Job {
                    hwnd: h,
                    exe: exe.to_string(),
                    started: Instant::now(),
                    kind: JobKind::Chromium { sent: None, others_before: HashSet::new(), seen_new: None },
                });
            }
            if self.saved.browsers_closed.remove(exe) {
                self.dirty = true;
            }
        }

        // --- File Explorer
        if exe == EXPLORER_EXE && !same_exe_open {
            if let Some(url) = self.saved.explorer.take() {
                self.dirty = true;
                self.jobs.push(Job {
                    hwnd: h,
                    exe: exe.to_string(),
                    started: Instant::now(),
                    kind: JobKind::ExplorerNav { url },
                });
            }
        }

        // --- Office
        if let Some(app) = OfficeApp::from_exe(exe) {
            let start_screen = title_now.trim() == app.reg_name();
            if !same_exe_open && start_screen {
                if let Some(docs) = self.saved.office.remove(exe) {
                    self.dirty = true;
                    for d in &docs {
                        log(&format!("{exe}: reopening {d}"));
                        if d.starts_with("http") {
                            shell_open(&format!("{}:ofe|u|{d}", app.protocol()), None);
                        } else {
                            shell_open(d, None);
                        }
                    }
                    if !docs.is_empty() {
                        self.jobs.push(Job {
                            hwnd: h,
                            exe: exe.to_string(),
                            started: Instant::now(),
                            kind: JobKind::OfficeStart { opened_at: Instant::now() },
                        });
                    }
                }
            } else if !start_screen && self.saved.office.remove(exe).is_some() {
                // Opened straight into a document: the old list is stale.
                self.dirty = true;
            }
        }
    }

    /// A tracked window closed. `remaining` = other windows of the same exe.
    pub fn on_window_closed(&mut self, h: HWND, exe: &str, last_title: &str, remaining: usize) {
        if self.discard.remove(&(h as isize)) {
            return;
        }
        if exe == FIREFOX_EXE {
            self.check_firefox(true);
        }
        if exe == EXPLORER_EXE && remaining == 0 {
            let url = self.explorer_seen.remove(&(h as isize));
            if let Some(u) = url.filter(|u| !u.is_empty()) {
                log(&format!("explorer: closed on {u}"));
                self.saved.explorer = Some(u);
                self.dirty = true;
            }
        }
        if CHROMIUM_EXES.contains(&exe) && remaining == 0 && !is_blank_browser_title(last_title) {
            self.saved.browsers_closed.insert(exe.to_string());
            self.dirty = true;
        }
        if let Some(app) = OfficeApp::from_exe(exe) {
            let now = Instant::now();
            if let Some(doc) = office_doc_from_title(last_title, app) {
                match office_path(app, &doc) {
                    Some(p) => self.office_recent.push((exe.to_string(), p, now)),
                    None => log(&format!("{exe}: \"{doc}\" not found in recent files")),
                }
            }
            if remaining == 0 {
                let mut docs: Vec<String> = Vec::new();
                for (e, p, t) in &self.office_recent {
                    if e == exe && now.duration_since(*t) < Duration::from_secs(20) && !docs.contains(p) {
                        docs.push(p.clone());
                    }
                }
                self.office_recent.retain(|(e, _, _)| e != exe);
                if !docs.is_empty() {
                    log(&format!("{exe}: closed with {} document(s) open", docs.len()));
                    self.saved.office.insert(exe.to_string(), docs);
                    self.dirty = true;
                }
            }
        }
    }

    /// Called every 50 ms with every tracked window.
    pub fn tick(&mut self, wins: &[WinInfo]) {
        // Firefox: keep its restore-session setting on (cheap, every 30 s).
        if self.last_firefox_check.map_or(true, |t| t.elapsed() > Duration::from_secs(30)) {
            self.check_firefox(false);
        }

        // Store: tell the worker which windows to read; take its readings.
        let store_wins: Vec<isize> = wins.iter().filter(|w| w.exe == STORE_EXE).map(|w| w.hwnd as isize).collect();
        let explorer_wins: Vec<isize> =
            wins.iter().filter(|w| w.exe == EXPLORER_EXE).map(|w| w.hwnd as isize).collect();
        if let Ok(mut sh) = self.shared.lock() {
            // Keep the folder of closing windows until on_window_closed has read it.
            for h in &explorer_wins {
                if !sh.explorer_targets.contains(h) {
                    sh.explorer_targets.push(*h);
                }
            }
            sh.explorer_targets.retain(|h| explorer_wins.contains(h) || unsafe { IsWindow(*h as HWND) } != 0);
            let keep = sh.explorer_targets.clone();
            sh.explorer_urls.retain(|h, _| keep.contains(h));
            for (h, u) in &sh.explorer_urls {
                self.explorer_seen.insert(*h, u.clone());
            }
            if self.explorer_seen.len() > 64 {
                self.explorer_seen.retain(|h, _| keep.contains(h));
            }
            sh.targets = store_wins.clone();
            sh.obs.retain(|k, _| store_wins.contains(k));
            if Instant::now() > self.store_accept_after {
                // Use the window that was read most recently.
                if let Some(o) = sh.obs.values().max_by_key(|o| o.at).cloned() {
                    if o.at > self.store_accept_after {
                        match o.page {
                            Some(mut p) => {
                                if p.product_id.is_empty() {
                                    p.product_id = sh.ids.get(&p.title).cloned().unwrap_or_default();
                                }
                                if self.saved.store.as_ref() != Some(&p) {
                                    log(&format!("store: on \"{}\" by {} ({})", p.title, p.publisher, p.product_id));
                                    self.saved.store = Some(p);
                                    self.dirty = true;
                                }
                            }
                            None if o.repeats >= 2 && self.saved.store.is_some() => {
                                log("store: left the product page");
                                self.saved.store = None;
                                self.dirty = true;
                            }
                            None => {}
                        }
                    }
                }
            }
        }

        self.run_jobs(wins);
    }

    fn run_jobs(&mut self, wins: &[WinInfo]) {
        let mut done: Vec<usize> = Vec::new();
        for (i, job) in self.jobs.iter_mut().enumerate() {
            let alive = unsafe { IsWindow(job.hwnd) } != 0;
            let age = job.started.elapsed();
            match &mut job.kind {
                JobKind::Chromium { sent, others_before, seen_new } => {
                    if !alive {
                        if sent.is_some() {
                            log(&format!("{}: the blank window closed by itself", job.exe));
                        }
                        done.push(i);
                        continue;
                    }
                    match sent {
                        None => {
                            if age > Duration::from_secs(6) {
                                log(&format!("{}: never got the keyboard, gave up", job.exe));
                                done.push(i);
                                continue;
                            }
                            if age < Duration::from_millis(300) {
                                continue;
                            }
                            let fg = unsafe { GetForegroundWindow() };
                            if fg != job.hwnd {
                                if age > Duration::from_millis(800) {
                                    force_foreground(job.hwnd);
                                }
                                continue;
                            }
                            *others_before = wins
                                .iter()
                                .filter(|w| w.exe == job.exe && w.hwnd != job.hwnd)
                                .map(|w| w.hwnd as isize)
                                .collect();
                            send_keys(&[VK_CONTROL, VK_SHIFT], b'T' as VIRTUAL_KEY);
                            log(&format!("{}: sent reopen-closed-window", job.exe));
                            *sent = Some(Instant::now());
                        }
                        Some(at) => {
                            let new_window = wins.iter().find(|w| {
                                w.exe == job.exe
                                    && w.hwnd != job.hwnd
                                    && !others_before.contains(&(w.hwnd as isize))
                                    && unsafe { IsWindowVisible(w.hwnd) } != 0
                                    && !is_blank_browser_title(&title(w.hwnd))
                            });
                            let t = title(job.hwnd);
                            if let (Some(nw), true) = (new_window, is_blank_browser_title(&t)) {
                                // The session came back in its own window. Some
                                // browsers then close the blank one themselves;
                                // give them a moment before doing it for them.
                                match seen_new {
                                    None => {
                                        log(&format!("{}: session back in \"{}\"", job.exe, title(nw.hwnd)));
                                        *seen_new = Some(Instant::now());
                                    }
                                    Some(s) if s.elapsed() > Duration::from_millis(1500) => {
                                        log(&format!("{}: closing the leftover blank window", job.exe));
                                        self.discard.insert(job.hwnd as isize);
                                        unsafe { PostMessageW(job.hwnd, WM_CLOSE, 0, 0) };
                                        done.push(i);
                                    }
                                    Some(_) => {}
                                }
                            } else if !is_blank_browser_title(&t) {
                                log(&format!("{}: session back in the same window", job.exe));
                                done.push(i);
                            } else if at.elapsed() > Duration::from_secs(5) {
                                log(&format!("{}: nothing came back", job.exe));
                                done.push(i);
                            }
                        }
                    }
                }
                JobKind::ExplorerNav { url } => {
                    if !alive || age > Duration::from_secs(6) {
                        done.push(i);
                        continue;
                    }
                    let cur = self.shared.lock().ok().and_then(|s| s.explorer_urls.get(&(job.hwnd as isize)).cloned());
                    match cur {
                        None => {} // not read yet
                        Some(c) if c.is_empty() => {
                            log(&format!("explorer: back to {url}"));
                            if let Ok(mut s) = self.shared.lock() {
                                s.navigate.push((job.hwnd as isize, url.clone()));
                            }
                            done.push(i);
                        }
                        Some(_) => done.push(i), // opened on a specific folder: leave it
                    }
                }
                JobKind::OfficeStart { opened_at } => {
                    if !alive || age > Duration::from_secs(60) {
                        done.push(i);
                        continue;
                    }
                    let doc_up = wins.iter().any(|w| w.exe == job.exe && w.hwnd != job.hwnd);
                    let app = OfficeApp::from_exe(&job.exe);
                    let still_start = app.is_some_and(|a| title(job.hwnd).trim() == a.reg_name());
                    if !still_start {
                        done.push(i);
                    } else if doc_up && opened_at.elapsed() > Duration::from_millis(500) {
                        log(&format!("{}: documents open, closing the start screen", job.exe));
                        self.discard.insert(job.hwnd as isize);
                        unsafe { PostMessageW(job.hwnd, WM_CLOSE, 0, 0) };
                        done.push(i);
                    }
                }
            }
        }
        for i in done.into_iter().rev() {
            self.jobs.remove(i);
        }
    }

    /// Store id from the cache (lookups happen on the worker thread; if it
    /// never found one, the caller falls back to a Store search link).
    fn lookup_id(&self, p: &StorePage) -> String {
        self.shared.lock().ok().and_then(|sh| sh.ids.get(&p.title).cloned()).unwrap_or_default()
    }

    fn check_firefox(&mut self, force: bool) {
        if !force && self.last_firefox_check.is_some_and(|t| t.elapsed() < Duration::from_secs(30)) {
            return;
        }
        self.last_firefox_check = Some(Instant::now());
        for dir in firefox_profiles() {
            ensure_firefox_restore(&dir);
        }
    }
}

// ---------------------------------------------------------------------------
// Firefox

fn firefox_profiles() -> Vec<PathBuf> {
    let mut roots: Vec<PathBuf> = Vec::new();
    if let Some(a) = std::env::var_os("APPDATA") {
        roots.push(PathBuf::from(a).join("Mozilla\\Firefox\\Profiles"));
    }
    // Firefox from the Microsoft Store keeps its profiles in its package.
    if let Some(l) = std::env::var_os("LOCALAPPDATA") {
        if let Ok(rd) = std::fs::read_dir(PathBuf::from(l).join("Packages")) {
            for e in rd.flatten() {
                if e.file_name().to_string_lossy().starts_with("Mozilla.Firefox") {
                    roots.push(e.path().join("LocalCache\\Roaming\\Mozilla\\Firefox\\Profiles"));
                }
            }
        }
    }
    let mut out = Vec::new();
    for r in roots {
        if let Ok(rd) = std::fs::read_dir(r) {
            out.extend(rd.flatten().map(|e| e.path()).filter(|p| p.is_dir()));
        }
    }
    out
}

const FF_PREF: &str = "user_pref(\"browser.startup.page\", 3);";

fn ensure_firefox_restore(profile: &std::path::Path) {
    let p = profile.join("user.js");
    let cur = std::fs::read_to_string(&p).unwrap_or_default();
    if cur.lines().any(|l| l.replace(' ', "") == FF_PREF.replace(' ', "")) {
        return;
    }
    // Drop any other value for the same pref, then add ours.
    let mut out: String = cur
        .lines()
        .filter(|l| !l.contains("\"browser.startup.page\""))
        .map(|l| format!("{l}\r\n"))
        .collect();
    out.push_str("// Added by WhereWasI: reopen your previous windows and tabs.\r\n");
    out.push_str(FF_PREF);
    out.push_str("\r\n");
    match std::fs::write(&p, out) {
        Ok(_) => log(&format!("firefox: restore-session switched on in {}", p.display())),
        Err(e) => log(&format!("firefox: could not write {}: {e}", p.display())),
    }
}

// ---------------------------------------------------------------------------
// keyboard

fn key(vk: VIRTUAL_KEY, up: bool) -> INPUT {
    INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 {
            ki: KEYBDINPUT { wVk: vk, wScan: 0, dwFlags: if up { KEYEVENTF_KEYUP } else { 0 }, time: 0, dwExtraInfo: 0 },
        },
    }
}

fn send_keys(mods: &[VIRTUAL_KEY], k: VIRTUAL_KEY) {
    let mut v: Vec<INPUT> = mods.iter().map(|m| key(*m, false)).collect();
    v.push(key(k, false));
    v.push(key(k, true));
    v.extend(mods.iter().rev().map(|m| key(*m, true)));
    unsafe { SendInput(v.len() as u32, v.as_ptr(), std::mem::size_of::<INPUT>() as i32) };
}

/// Windows only lets the foreground app hand over the foreground. A tap of
/// Alt counts as user input and lifts that lock for us.
fn force_foreground(h: HWND) {
    let v = [key(VK_MENU, false), key(VK_MENU, true)];
    unsafe {
        SendInput(2, v.as_ptr(), std::mem::size_of::<INPUT>() as i32);
        SetForegroundWindow(h);
    }
}

// ---------------------------------------------------------------------------
// Office recent files (registry)

fn reg_subkeys(root: HKEY, path: &str) -> Vec<String> {
    let mut out = Vec::new();
    unsafe {
        let mut k: HKEY = null_mut();
        if RegOpenKeyExW(root, w(path).as_ptr(), 0, KEY_READ, &mut k) != 0 {
            return out;
        }
        for i in 0.. {
            let mut buf = [0u16; 256];
            let mut len = buf.len() as u32;
            if RegEnumKeyExW(k, i, buf.as_mut_ptr(), &mut len, null_mut(), null_mut(), null_mut(), null_mut()) != 0 {
                break;
            }
            out.push(String::from_utf16_lossy(&buf[..len as usize]));
        }
        RegCloseKey(k);
    }
    out
}

fn reg_string_values(root: HKEY, path: &str) -> Vec<(String, String)> {
    let mut out = Vec::new();
    unsafe {
        let mut k: HKEY = null_mut();
        if RegOpenKeyExW(root, w(path).as_ptr(), 0, KEY_READ, &mut k) != 0 {
            return out;
        }
        for i in 0.. {
            let mut name = [0u16; 256];
            let mut nlen = name.len() as u32;
            let mut data = vec![0u16; 2048];
            let mut dlen = (data.len() * 2) as u32;
            let mut ty = 0u32;
            let r = RegEnumValueW(k, i, name.as_mut_ptr(), &mut nlen, null_mut(), &mut ty, data.as_mut_ptr() as *mut u8, &mut dlen);
            if r == ERROR_NO_MORE_ITEMS {
                break;
            }
            if r != 0 || (ty != REG_SZ && ty != REG_EXPAND_SZ) {
                continue;
            }
            let d = &data[..(dlen as usize / 2)];
            let d = d.iter().position(|c| *c == 0).map_or(d, |z| &d[..z]);
            out.push((String::from_utf16_lossy(&name[..nlen as usize]), String::from_utf16_lossy(d)));
        }
        RegCloseKey(k);
    }
    out
}

/// Find the full path of an open Office document from its title-bar name,
/// using Office's own recent-files list.
fn office_path(app: OfficeApp, doc: &str) -> Option<String> {
    let base = format!("Software\\Microsoft\\Office\\16.0\\{}", app.reg_name());
    let mut lists = vec![format!("{base}\\File MRU")];
    for id in reg_subkeys(HKEY_CURRENT_USER, &format!("{base}\\User MRU")) {
        lists.push(format!("{base}\\User MRU\\{id}\\File MRU"));
    }
    let mut best: Option<(u32, String)> = None;
    for l in lists {
        for (name, val) in reg_string_values(HKEY_CURRENT_USER, &l) {
            let Some(n) = name.strip_prefix("Item ").and_then(|n| n.trim().parse::<u32>().ok()) else { continue };
            let Some(p) = path_from_mru_value(&val) else { continue };
            if path_matches_doc(&p, doc) && best.as_ref().map_or(true, |(bn, _)| n < *bn) {
                best = Some((n, p));
            }
        }
    }
    best.map(|(_, p)| p)
}

// ---------------------------------------------------------------------------
// Microsoft Store: product id lookup over HTTPS (WinHTTP)

fn store_search(name: &str, publisher: &str) -> Option<String> {
    let body = serde_json::json!({ "Query": { "KeyWord": name, "MatchType": "Substring" }, "MaximumResults": 25 }).to_string();
    let resp = https_post("storeedgefd.dsx.mp.microsoft.com", "/v9.0/manifestSearch", &body)?;
    let id = product_id_from_search(&resp, name, publisher);
    log(&format!("store: id for \"{name}\" = {}", id.as_deref().unwrap_or("not found")));
    id
}

fn https_post(host: &str, path: &str, body: &str) -> Option<String> {
    unsafe {
        let s = WinHttpOpen(w("WhereWasI").as_ptr(), WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY, std::ptr::null(), std::ptr::null(), 0);
        if s.is_null() {
            return None;
        }
        WinHttpSetTimeouts(s, 5000, 5000, 8000, 8000);
        let mut out = None;
        let c = WinHttpConnect(s, w(host).as_ptr(), INTERNET_DEFAULT_HTTPS_PORT as u16, 0);
        if !c.is_null() {
            let r = WinHttpOpenRequest(c, w("POST").as_ptr(), w(path).as_ptr(), std::ptr::null(), std::ptr::null(), std::ptr::null(), WINHTTP_FLAG_SECURE);
            if !r.is_null() {
                let hdr = w("Content-Type: application/json\r\n");
                let ok = WinHttpSendRequest(r, hdr.as_ptr(), u32::MAX, body.as_ptr() as *const _, body.len() as u32, body.len() as u32, 0) != 0
                    && WinHttpReceiveResponse(r, null_mut()) != 0;
                if ok {
                    let mut data: Vec<u8> = Vec::new();
                    loop {
                        let mut avail = 0u32;
                        if WinHttpQueryDataAvailable(r, &mut avail) == 0 || avail == 0 {
                            break;
                        }
                        let mut buf = vec![0u8; avail as usize];
                        let mut read = 0u32;
                        if WinHttpReadData(r, buf.as_mut_ptr() as *mut _, avail, &mut read) == 0 || read == 0 {
                            break;
                        }
                        data.extend_from_slice(&buf[..read as usize]);
                        if data.len() > 4 << 20 {
                            break;
                        }
                    }
                    out = String::from_utf8(data).ok();
                } else {
                    log(&format!("https {host}{path} failed: {}", GetLastError()));
                }
                WinHttpCloseHandle(r);
            }
            WinHttpCloseHandle(c);
        }
        WinHttpCloseHandle(s);
        out
    }
}

// ---------------------------------------------------------------------------
// Microsoft Store: reading the page (UI Automation, on its own thread)

fn store_worker(shared: Arc<Mutex<Shared>>) {
    use windows::core::Interface as _;
    use windows::Win32::System::Com::{CoCreateInstance, CoInitializeEx, CLSCTX_INPROC_SERVER, COINIT_MULTITHREADED};
    use windows::Win32::UI::Accessibility::*;

    let uia: IUIAutomation = unsafe {
        let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
        match CoCreateInstance(&CUIAutomation, None, CLSCTX_INPROC_SERVER) {
            Ok(u) => u,
            Err(e) => {
                log(&format!("store: UI Automation unavailable: {e}"));
                return;
            }
        }
    };
    let setup = || -> windows::core::Result<(IUIAutomationCacheRequest, IUIAutomationCondition)> {
        unsafe {
            let cr = uia.CreateCacheRequest()?;
            for p in [UIA_NamePropertyId, UIA_ControlTypePropertyId, UIA_BoundingRectanglePropertyId, UIA_HeadingLevelPropertyId] {
                cr.AddProperty(p)?;
            }
            Ok((cr, uia.CreateTrueCondition()?))
        }
    };
    let Ok((cache, all)) = setup() else {
        log("store: UI Automation setup failed");
        return;
    };
    let mut dumped: HashSet<isize> = HashSet::new();
    let mut last: HashMap<isize, Option<StorePage>> = HashMap::new();
    let mut last_store = Instant::now();

    loop {
        std::thread::sleep(Duration::from_millis(250));
        explorer_pass(&shared);
        if last_store.elapsed() < Duration::from_millis(1200) {
            continue;
        }
        last_store = Instant::now();
        let targets = shared.lock().map(|s| s.targets.clone()).unwrap_or_default();
        last.retain(|k, _| targets.contains(k));
        for hw in targets {
            let h = windows::Win32::Foundation::HWND(hw as *mut _);
            let items: Vec<UiItem> = unsafe {
                let Ok(root) = uia.ElementFromHandle(h) else { continue };
                let Ok(arr) = root.FindAllBuildCache(TreeScope_Descendants, &all, &cache) else { continue };
                let n = arr.Length().unwrap_or(0).min(3000);
                let mut v = Vec::with_capacity(n as usize);
                for i in 0..n {
                    let Ok(e) = arr.GetElement(i) else { continue };
                    let name = e.CachedName().map(|b| b.to_string()).unwrap_or_default();
                    if name.trim().is_empty() {
                        continue;
                    }
                    let ct = e.CachedControlType().map(|c| c.0).unwrap_or(0);
                    let kind = if ct == UIA_TextControlTypeId.0 {
                        UiKind::Text
                    } else if ct == UIA_ButtonControlTypeId.0 {
                        UiKind::Button
                    } else if ct == UIA_HyperlinkControlTypeId.0 {
                        UiKind::Link
                    } else {
                        UiKind::Other
                    };
                    let r = e.CachedBoundingRectangle().unwrap_or_default();
                    let heading = e
                        .GetCachedPropertyValue(UIA_HeadingLevelPropertyId)
                        .ok()
                        .and_then(|v| i32::try_from(&v).ok())
                        .map(|l| if (80051..=80059).contains(&l) { l - 80050 } else { 0 })
                        .unwrap_or(0);
                    v.push(UiItem { name, kind, left: r.left, top: r.top, right: r.right, bottom: r.bottom, heading });
                }
                let _ = root.as_raw();
                v
            };
            if items.is_empty() {
                continue;
            }
            let page = store_page_from_ui(&items);
            if page.is_none() && !dumped.contains(&hw) && items.len() > 15 {
                // Once per window: what the Store looked like when no product
                // page was found (helps fix the reader if Microsoft changes it).
                dumped.insert(hw);
                let mut d = String::from("store: page read (not a product page):");
                for it in items.iter().take(70) {
                    d.push_str(&format!(
                        "\n    {:?} h{} [{},{} {}x{}] {}",
                        it.kind,
                        it.heading,
                        it.left,
                        it.top,
                        it.right - it.left,
                        it.bottom - it.top,
                        it.name.chars().take(60).collect::<String>()
                    ));
                }
                log(&d);
            }
            // Look up the Store id for a new product (network, off the UI thread).
            if let Some(p) = &page {
                let known = shared.lock().map(|s| s.ids.contains_key(&p.title)).unwrap_or(true);
                if !known {
                    if let Some(id) = store_search(&p.title, &p.publisher) {
                        if let Ok(mut s) = shared.lock() {
                            s.ids.insert(p.title.clone(), id);
                        }
                    }
                }
            }
            let prev = last.get(&hw).cloned();
            let same = prev.as_ref() == Some(&page);
            last.insert(hw, page.clone());
            if let Ok(mut s) = shared.lock() {
                let repeats = if same { s.obs.get(&hw).map_or(1, |o| o.repeats + 1) } else { 1 };
                s.obs.insert(hw, StoreObs { page, at: Instant::now(), repeats });
            }
        }
    }
}

// ---------------------------------------------------------------------------
// File Explorer: which folder each window shows, and sending it back there
// (Shell.Application's window list; runs on the worker thread).

fn explorer_pass(shared: &Arc<Mutex<Shared>>) {
    use windows::core::{Interface, BSTR, VARIANT};
    use windows::Win32::System::Com::{CoCreateInstance, CLSCTX_ALL};
    use windows::Win32::UI::Shell::{IShellWindows, IWebBrowser2, ShellWindows};

    let (targets, nav) = match shared.lock() {
        Ok(mut s) => (s.explorer_targets.clone(), std::mem::take(&mut s.navigate)),
        Err(_) => return,
    };
    if targets.is_empty() && nav.is_empty() {
        return;
    }
    let mut urls: HashMap<isize, String> = HashMap::new();
    unsafe {
        let Ok(sw) = CoCreateInstance::<_, IShellWindows>(&ShellWindows, None, CLSCTX_ALL) else { return };
        let n = sw.Count().unwrap_or(0);
        for i in 0..n {
            let Ok(d) = sw.Item(&VARIANT::from(i)) else { continue };
            let Ok(wb) = d.cast::<IWebBrowser2>() else { continue };
            let Ok(hw) = wb.HWND() else { continue };
            let hw = hw.0;
            if !targets.contains(&hw) {
                continue;
            }
            let url = wb.LocationURL().map(|b| b.to_string()).unwrap_or_default();
            // With tabs, several entries share a window; the one whose name
            // is in the title bar is the tab on show.
            let name = wb.LocationName().map(|b| b.to_string()).unwrap_or_default();
            let active = !name.is_empty() && crate::win::title(hw as HWND).starts_with(&name);
            if active || !urls.contains_key(&hw) {
                urls.insert(hw, url);
            }
            for (nh, nurl) in &nav {
                if *nh == hw {
                    // Explorer is another process: every argument must be a
                    // real (empty) VARIANT, not a null pointer.
                    let v = VARIANT::from(BSTR::from(nurl.as_str()));
                    let e0 = VARIANT::default();
                    let (e1, e2, e3) = (VARIANT::default(), VARIANT::default(), VARIANT::default());
                    if let Err(e) = wb.Navigate2(&v, Some(&e0), Some(&e1), Some(&e2), Some(&e3)) {
                        log(&format!("explorer: navigate failed: {e}"));
                    }
                }
            }
        }
    }
    if let Ok(mut s) = shared.lock() {
        for (h, u) in urls {
            s.explorer_urls.insert(h, u);
        }
    }
}
