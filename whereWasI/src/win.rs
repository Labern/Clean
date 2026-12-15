//! Win32 side: tray icon, window-event hooks, save/restore engine.
//!
//! Model: every eligible top-level window is tracked from the moment it is
//! shown. Its last placement is kept up to date while it lives; when it is
//! destroyed, that placement is pushed to a per-app list of "closed slots".
//! When a new window of the same app appears, we wait for it to settle, pick
//! the best closed slot (same title first, else most recent) and apply it with
//! SetWindowPlacement, then re-check a few times in case the app moves itself.

use crate::logic::{app_key, Rect, Slot, Store};
use crate::restore::{Content, WinInfo, STORE_EXE};
use std::cell::{Cell, RefCell};
use std::collections::{HashMap, HashSet, VecDeque};
use std::ffi::c_void;
use std::io::Write as _;
use std::path::PathBuf;
use std::ptr::{null, null_mut};
use std::sync::OnceLock;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use windows_sys::Win32::Foundation::*;
use windows_sys::Win32::Graphics::Dwm::{DwmGetWindowAttribute, DWMWA_CLOAKED};
use windows_sys::Win32::Graphics::Gdi::{
    GetMonitorInfoW, MonitorFromWindow, MONITORINFO, MONITORINFOEXW, MONITOR_DEFAULTTONEAREST,
};
use windows_sys::Win32::System::LibraryLoader::GetModuleHandleW;
use windows_sys::Win32::System::Registry::*;
use windows_sys::Win32::System::SystemInformation::GetLocalTime;
use windows_sys::Win32::System::Threading::{
    CreateMutexW, GetCurrentProcessId, OpenProcess, QueryFullProcessImageNameW,
    PROCESS_NAME_WIN32, PROCESS_QUERY_LIMITED_INFORMATION,
};
use windows_sys::Win32::UI::Accessibility::{SetWinEventHook, UnhookWinEvent, HWINEVENTHOOK};
use windows_sys::Win32::UI::HiDpi::{
    SetProcessDpiAwarenessContext, DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2,
};
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{GetAsyncKeyState, VK_LBUTTON};
use windows_sys::Win32::UI::Shell::{
    ShellExecuteW, Shell_NotifyIconW, NIF_ICON, NIF_INFO, NIF_MESSAGE, NIF_TIP, NIM_ADD,
    NIM_DELETE, NIM_MODIFY, NOTIFYICONDATAW,
};
use windows_sys::Win32::UI::WindowsAndMessaging::*;

pub const VERSION: &str = env!("CARGO_PKG_VERSION");
const APP_NAME: &str = "WhereWasI";
const REPO_URL: &str = "https://github.com/Labern/labern.github.io";
const WND_CLASS: &str = "WhereWasI.Main";

const WM_TRAY: u32 = WM_APP + 1;
const WM_EVENTS: u32 = WM_APP + 2;
const WM_SHOWHELP: u32 = WM_APP + 3;
const TIMER_TICK: usize = 1;
const TIMER_SAVE: usize = 2;

const CMD_PAUSE: usize = 10;
const CMD_STARTUP: usize = 11;
const CMD_HELP: usize = 12;
const CMD_FEEDBACK: usize = 13;
const CMD_FOLDER: usize = 14;
const CMD_IGNORE: usize = 15;
const CMD_FORGET: usize = 16;
const CMD_QUIT: usize = 17;

// WinEvent ids (winuser.h).
const EV_MOVESIZESTART: u32 = 0x000A;
const EV_MOVESIZEEND: u32 = 0x000B;
const EV_MINIMIZESTART: u32 = 0x0016;
const EV_MINIMIZEEND: u32 = 0x0017;
const EV_DESTROY: u32 = 0x8001;
const EV_SHOW: u32 = 0x8002;
const EV_HIDE: u32 = 0x8003;
const EV_LOCATIONCHANGE: u32 = 0x800B;
const EV_NAMECHANGE: u32 = 0x800C;
const EV_CLOAKED: u32 = 0x8017;
const EV_UNCLOAKED: u32 = 0x8018;

/// After a reposition, look again at these offsets and re-apply if the app
/// moved itself back (Chrome, Office and Electron apps often do).
const VERIFY_AT_MS: [u64; 4] = [250, 600, 1200, 2000];
const MAX_REAPPLY: u32 = 3;

/// Processes whose windows are never touched.
const SKIP_EXES: &[&str] = &[
    "searchhost.exe",
    "searchapp.exe",
    "startmenuexperiencehost.exe",
    "shellexperiencehost.exe",
    "textinputhost.exe",
    "lockapp.exe",
    "systemsettingsbroker.exe",
    "screenclippinghost.exe",
    "snippingtool.exe",
    "taskmgr.exe",
    "wherewasi.exe",
];

/// Window classes that are never real app windows.
const SKIP_CLASSES: &[&str] = &[
    "#32770",
    "Shell_TrayWnd",
    "Shell_SecondaryTrayWnd",
    "Progman",
    "WorkerW",
    "Windows.UI.Core.CoreWindow",
    "tooltips_class32",
    "NotifyIconOverflowWindow",
    "TopLevelWindowForOverflowXamlIsland",
    "XamlExplorerHostIslandWindow",
    "ForegroundStaging",
    "MultitaskingViewFrame",
    "TaskListThumbnailWnd",
    "Ghost",
    "ConsoleWindowClass",
];

// ---------------------------------------------------------------------------
// small helpers

pub(crate) fn w(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(std::iter::once(0)).collect()
}

fn from_w(buf: &[u16]) -> String {
    let n = buf.iter().position(|&c| c == 0).unwrap_or(buf.len());
    String::from_utf16_lossy(&buf[..n])
}

fn now_secs() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

pub(crate) fn data_dir() -> PathBuf {
    static DIR: OnceLock<PathBuf> = OnceLock::new();
    DIR.get_or_init(|| {
        let base = std::env::var_os("LOCALAPPDATA")
            .map(PathBuf::from)
            .unwrap_or_else(std::env::temp_dir);
        let d = base.join(APP_NAME);
        let _ = std::fs::create_dir_all(&d);
        d
    })
    .clone()
}

fn log_path() -> PathBuf {
    data_dir().join("log.txt")
}

pub fn log(msg: &str) {
    let path = log_path();
    if std::fs::metadata(&path).map(|m| m.len() > 1_000_000).unwrap_or(false) {
        let _ = std::fs::rename(&path, data_dir().join("log.old.txt"));
    }
    let t = unsafe {
        let mut st = std::mem::zeroed();
        GetLocalTime(&mut st);
        st
    };
    if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(&path) {
        let _ = writeln!(
            f,
            "{:04}-{:02}-{:02} {:02}:{:02}:{:02}.{:03}  {}",
            t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond, t.wMilliseconds, msg
        );
    }
}

fn mouse_down() -> bool {
    unsafe { (GetAsyncKeyState(VK_LBUTTON as i32) as u16 & 0x8000) != 0 }
}

pub(crate) fn title(h: HWND) -> String {
    let mut buf = [0u16; 512];
    let n = unsafe { InternalGetWindowText(h, buf.as_mut_ptr(), buf.len() as i32) };
    String::from_utf16_lossy(&buf[..n.max(0) as usize])
}

fn class_name(h: HWND) -> String {
    let mut buf = [0u16; 256];
    let n = unsafe { GetClassNameW(h, buf.as_mut_ptr(), buf.len() as i32) };
    String::from_utf16_lossy(&buf[..n.max(0) as usize])
}

fn window_pid(h: HWND) -> u32 {
    let mut pid = 0u32;
    unsafe { GetWindowThreadProcessId(h, &mut pid) };
    pid
}

fn exe_name(pid: u32) -> Option<String> {
    unsafe {
        let hp = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, 0, pid);
        if hp.is_null() {
            return None;
        }
        let mut buf = [0u16; 1024];
        let mut len = buf.len() as u32;
        let ok = QueryFullProcessImageNameW(hp, PROCESS_NAME_WIN32, buf.as_mut_ptr(), &mut len);
        CloseHandle(hp);
        if ok == 0 {
            return None;
        }
        let full = String::from_utf16_lossy(&buf[..len as usize]);
        full.rsplit(['\\', '/']).next().map(|s| s.to_ascii_lowercase())
    }
}

fn is_cloaked(h: HWND) -> bool {
    let mut v: u32 = 0;
    let hr = unsafe {
        DwmGetWindowAttribute(h, DWMWA_CLOAKED as _, &mut v as *mut u32 as *mut c_void, 4)
    };
    hr == 0 && v != 0
}

/// Monitor device name and the offset between screen and workspace
/// coordinates on that monitor (non-zero when the taskbar is top/left).
fn monitor_of(h: HWND) -> (String, i32, i32) {
    unsafe {
        let hm = MonitorFromWindow(h, MONITOR_DEFAULTTONEAREST);
        let mut mi: MONITORINFOEXW = std::mem::zeroed();
        mi.monitorInfo.cbSize = std::mem::size_of::<MONITORINFOEXW>() as u32;
        if GetMonitorInfoW(hm, &mut mi as *mut MONITORINFOEXW as *mut MONITORINFO) == 0 {
            return (String::new(), 0, 0);
        }
        let m = mi.monitorInfo;
        (
            from_w(&mi.szDevice),
            m.rcWork.left - m.rcMonitor.left,
            m.rcWork.top - m.rcMonitor.top,
        )
    }
}

fn to_rect(r: &RECT) -> Rect {
    Rect { left: r.left, top: r.top, right: r.right, bottom: r.bottom }
}

fn to_win_rect(r: &Rect) -> RECT {
    RECT { left: r.left, top: r.top, right: r.right, bottom: r.bottom }
}

fn placement(h: HWND) -> Option<WINDOWPLACEMENT> {
    unsafe {
        let mut wp: WINDOWPLACEMENT = std::mem::zeroed();
        wp.length = std::mem::size_of::<WINDOWPLACEMENT>() as u32;
        (GetWindowPlacement(h, &mut wp) != 0).then_some(wp)
    }
}

/// Where the window is right now, as something we can put it back to.
fn read_slot(h: HWND) -> Option<Slot> {
    unsafe {
        let wp = placement(h)?;
        let iconic = IsIconic(h) != 0;
        let zoomed = IsZoomed(h) != 0;
        let maximized = if iconic { wp.flags & WPF_RESTORETOMAXIMIZED != 0 } else { zoomed };
        let (monitor, dx, dy) = monitor_of(h);
        let mut normal = to_rect(&wp.rcNormalPosition);

        // Snapped (half/quarter screen) windows report their pre-snap rect as
        // the "normal" one. Use what is actually on screen instead.
        if !iconic && !zoomed {
            let mut wr: RECT = std::mem::zeroed();
            if GetWindowRect(h, &mut wr) != 0 {
                let actual = Rect {
                    left: wr.left - dx,
                    top: wr.top - dy,
                    right: wr.right - dx,
                    bottom: wr.bottom - dy,
                };
                if actual.is_usable() && !actual.near(&normal, 8) {
                    normal = actual;
                }
            }
        }
        if !normal.is_usable() {
            return None;
        }
        Some(Slot { normal, maximized, title: title(h), monitor, ts: now_secs() })
    }
}

fn apply(h: HWND, s: &Slot) {
    unsafe {
        let Some(mut wp) = placement(h) else { return };
        let was_max = IsZoomed(h) != 0;
        let old_normal = to_rect(&wp.rcNormalPosition);
        wp.rcNormalPosition = to_win_rect(&s.normal);
        wp.flags = WPF_ASYNCWINDOWPLACEMENT;
        // A maximized window must be restored before it can be re-maximized on
        // a different monitor.
        if s.maximized && was_max && !old_normal.near(&s.normal, 2) {
            wp.showCmd = SW_SHOWNORMAL as u32;
            SetWindowPlacement(h, &wp);
        }
        wp.showCmd = if s.maximized { SW_SHOWMAXIMIZED as u32 } else { SW_SHOWNORMAL as u32 };
        SetWindowPlacement(h, &wp);
    }
}

/// Cheap structural test: is this a top-level, captioned, unowned app window?
fn basic_ok(h: HWND) -> bool {
    unsafe {
        if h.is_null() || GetAncestor(h, GA_ROOT) != h {
            return false;
        }
        if !GetWindow(h, GW_OWNER).is_null() {
            return false;
        }
        let style = GetWindowLongW(h, GWL_STYLE) as u32;
        let ex = GetWindowLongW(h, GWL_EXSTYLE) as u32;
        if style & WS_CHILD != 0 {
            return false;
        }
        if style & WS_CAPTION != WS_CAPTION && style & WS_THICKFRAME == 0 {
            return false;
        }
        if ex & WS_EX_TOOLWINDOW != 0 || ex & WS_EX_NOACTIVATE != 0 {
            return false;
        }
    }
    let class = class_name(h);
    !SKIP_CLASSES.contains(&class.as_str())
}

/// For UWP apps the visible frame belongs to ApplicationFrameHost.exe; the
/// real app owns a child CoreWindow.
fn uwp_child_exe(frame: HWND, frame_pid: u32) -> Option<String> {
    unsafe extern "system" fn cb(child: HWND, lp: LPARAM) -> BOOL {
        let st = &mut *(lp as *mut (u32, u32));
        let pid = window_pid(child);
        if pid != 0 && pid != st.0 {
            st.1 = pid;
            return 0;
        }
        1
    }
    let mut st: (u32, u32) = (frame_pid, 0);
    unsafe { EnumChildWindows(frame, Some(cb), &mut st as *mut (u32, u32) as LPARAM) };
    (st.1 != 0).then(|| exe_name(st.1)).flatten()
}

fn mb(owner: HWND, text: &str, flags: u32) -> i32 {
    unsafe { MessageBoxW(owner, w(text).as_ptr(), w(APP_NAME).as_ptr(), flags | MB_SETFOREGROUND) }
}

pub(crate) fn shell_open(target: &str, args: Option<&str>) {
    let a = args.map(w);
    unsafe {
        ShellExecuteW(
            null_mut(),
            w("open").as_ptr(),
            w(target).as_ptr(),
            a.as_ref().map_or(null(), |v| v.as_ptr()),
            null(),
            SW_SHOWNORMAL,
        );
    }
}

pub(crate) fn url_encode(s: &str) -> String {
    let mut out = String::new();
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => out.push(b as char),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn reg_get_str(root: HKEY, sub: &str, name: &str) -> Option<String> {
    let mut buf = [0u16; 1024];
    let mut size = (buf.len() * 2) as u32;
    let r = unsafe {
        RegGetValueW(
            root,
            w(sub).as_ptr(),
            w(name).as_ptr(),
            RRF_RT_REG_SZ,
            null_mut(),
            buf.as_mut_ptr() as *mut c_void,
            &mut size,
        )
    };
    (r == 0).then(|| from_w(&buf))
}

const RUN_KEY: &str = "Software\\Microsoft\\Windows\\CurrentVersion\\Run";

fn startup_enabled() -> bool {
    reg_get_str(HKEY_CURRENT_USER, RUN_KEY, APP_NAME).is_some()
}

fn set_startup(on: bool) {
    unsafe {
        let mut key: HKEY = null_mut();
        if RegOpenKeyExW(HKEY_CURRENT_USER, w(RUN_KEY).as_ptr(), 0, KEY_SET_VALUE, &mut key) != 0 {
            return;
        }
        if on {
            let exe = std::env::current_exe().unwrap_or_default();
            let val = w(&format!("\"{}\"", exe.display()));
            RegSetValueExW(
                key,
                w(APP_NAME).as_ptr(),
                0,
                REG_SZ,
                val.as_ptr() as *const u8,
                (val.len() * 2) as u32,
            );
        } else {
            RegDeleteValueW(key, w(APP_NAME).as_ptr());
        }
        RegCloseKey(key);
    }
}

// ---------------------------------------------------------------------------
// state

enum Phase {
    /// Just appeared; waiting for it to settle before restoring.
    Pending { since: Instant, title: String, title_since: Instant, drag: bool },
    /// We moved it; checking it stays put.
    Verifying { target: Slot, at: Instant, checks: usize, reapplies: u32 },
    /// Normal life: we follow where the user puts it.
    Live,
}

struct Tracked {
    key: String,
    exe: String,
    slot: Slot,
    phase: Phase,
}

struct App {
    store: Store,
    wins: HashMap<HWND, Tracked>,
    paused: bool,
    dirty: bool,
    ignore: HashSet<String>,
    ignore_mtime: Option<SystemTime>,
    own_pid: u32,
    msg_taskbar_created: u32,
    restores: u64,
    content: Content,
}

thread_local! {
    static APP: RefCell<Option<App>> = const { RefCell::new(None) };
    static QUEUE: RefCell<VecDeque<(u32, HWND)>> = RefCell::new(VecDeque::new());
    static POSTED: Cell<bool> = const { Cell::new(false) };
    static MAIN: Cell<HWND> = const { Cell::new(null_mut()) };
    static HOOKS: RefCell<Vec<HWINEVENTHOOK>> = const { RefCell::new(Vec::new()) };
}

/// Run `f` on the app state. Returns None if the state is busy (re-entrant
/// call from inside a modal loop) — callers simply skip in that case.
fn with_app<R>(f: impl FnOnce(&mut App) -> R) -> Option<R> {
    APP.with(|a| a.try_borrow_mut().ok().and_then(|mut g| g.as_mut().map(f)))
}

fn state_path() -> PathBuf {
    data_dir().join("positions.json")
}

fn ignore_path() -> PathBuf {
    data_dir().join("ignore.txt")
}

fn load_store() -> Store {
    std::fs::read_to_string(state_path())
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_else(Store::new)
}

impl App {
    fn reload_ignore(&mut self) {
        let p = ignore_path();
        let mtime = std::fs::metadata(&p).and_then(|m| m.modified()).ok();
        if mtime == self.ignore_mtime {
            return;
        }
        self.ignore_mtime = mtime;
        self.ignore = std::fs::read_to_string(&p)
            .unwrap_or_default()
            .lines()
            .map(|l| l.trim().to_ascii_lowercase())
            .filter(|l| !l.is_empty() && !l.starts_with('#'))
            .map(|l| if l.ends_with(".exe") { l } else { format!("{l}.exe") })
            .collect();
    }

    fn save(&mut self, force: bool) {
        self.content.save();
        if !self.dirty && !force {
            return;
        }
        let open = self
            .wins
            .values()
            .filter(|t| !t.key.is_empty() && !matches!(t.phase, Phase::Pending { .. }))
            .map(|t| (t.key.as_str(), &t.slot));
        let snap = self.store.snapshot_with(open);
        let tmp = data_dir().join("positions.json.tmp");
        match serde_json::to_vec_pretty(&snap) {
            Ok(bytes) => {
                if std::fs::write(&tmp, bytes).is_ok() {
                    let _ = std::fs::rename(&tmp, state_path());
                }
            }
            Err(e) => log(&format!("save failed: {e}")),
        }
        self.dirty = false;
    }

    /// Work out which app a window belongs to. None = leave it alone.
    fn identify(&self, h: HWND, title: &str) -> Option<(String, String)> {
        let pid = window_pid(h);
        if pid == 0 || pid == self.own_pid {
            return None;
        }
        let exe = exe_name(pid)?;
        let class = class_name(h);
        let (key, exe) = if exe == "applicationframehost.exe" {
            match uwp_child_exe(h, pid) {
                Some(child) => (app_key(&child, "uwp"), child),
                None if title == "Microsoft Store" => (app_key(STORE_EXE, "uwp"), STORE_EXE.to_string()),
                None if !title.is_empty() => (format!("uwp|{title}"), exe),
                None => return None,
            }
        } else {
            if exe == "explorer.exe" && class != "CabinetWClass" {
                return None;
            }
            (app_key(&exe, &class), exe)
        };
        if SKIP_EXES.contains(&exe.as_str()) || self.ignore.contains(&exe) {
            return None;
        }
        Some((key, exe))
    }

    fn adopt_existing(&mut self) {
        unsafe extern "system" fn cb(h: HWND, lp: LPARAM) -> BOOL {
            (*(lp as *mut Vec<HWND>)).push(h);
            1
        }
        let mut all: Vec<HWND> = Vec::new();
        unsafe { EnumWindows(Some(cb), &mut all as *mut Vec<HWND> as LPARAM) };
        let mut n = 0;
        for h in all {
            if unsafe { IsWindowVisible(h) } == 0 || is_cloaked(h) || !basic_ok(h) {
                continue;
            }
            let t = title(h);
            let Some((key, exe)) = self.identify(h, &t) else { continue };
            let Some(slot) = read_slot(h) else { continue };
            self.store.claim_matching(&key, &slot);
            self.wins.insert(h, Tracked { key, exe, slot, phase: Phase::Live });
            n += 1;
        }
        log(&format!("adopted {n} open windows"));
    }

    fn refresh(&mut self, h: HWND) {
        let Some(t) = self.wins.get_mut(&h) else { return };
        if !matches!(t.phase, Phase::Live) {
            return;
        }
        if let Some(s) = read_slot(h) {
            if !s.same_place(&t.slot) || s.title != t.slot.title {
                t.slot = s;
                self.dirty = true;
            }
        }
    }

    fn on_event(&mut self, ev: u32, h: HWND) {
        match ev {
            EV_SHOW | EV_UNCLOAKED => {
                if self.wins.contains_key(&h) {
                    self.refresh(h);
                    return;
                }
                if !basic_ok(h) {
                    return;
                }
                let now = Instant::now();
                self.wins.insert(
                    h,
                    Tracked {
                        key: String::new(),
                        exe: String::new(),
                        slot: Slot::default(),
                        phase: Phase::Pending {
                            since: now,
                            title: title(h),
                            title_since: now,
                            drag: mouse_down(),
                        },
                    },
                );
            }
            EV_MOVESIZESTART => {
                // The user grabbed it: their choice wins over ours.
                if let Some(t) = self.wins.get_mut(&h) {
                    match &mut t.phase {
                        Phase::Pending { drag, .. } => *drag = true,
                        Phase::Verifying { .. } => t.phase = Phase::Live,
                        Phase::Live => {}
                    }
                }
            }
            EV_MINIMIZESTART if matches!(self.wins.get(&h).map(|t| &t.phase), Some(Phase::Verifying { .. })) => {
                if let Some(t) = self.wins.get_mut(&h) {
                    t.phase = Phase::Live;
                }
                self.refresh(h);
            }
            EV_LOCATIONCHANGE | EV_MOVESIZEEND | EV_MINIMIZESTART | EV_MINIMIZEEND
            | EV_NAMECHANGE | EV_HIDE | EV_CLOAKED => self.refresh(h),
            EV_DESTROY => {
                if let Some(t) = self.wins.remove(&h) {
                    if !t.key.is_empty() && !matches!(t.phase, Phase::Pending { .. }) {
                        let remaining = self.wins.values().filter(|o| o.exe == t.exe).count();
                        let discarded = self.content.discard.contains(&(h as isize));
                        self.content.on_window_closed(h, &t.exe, &t.slot.title, remaining);
                        if discarded {
                            log(&format!("closed {} (leftover window, not remembered)", t.exe));
                            return;
                        }
                        let mut s = t.slot;
                        s.ts = now_secs();
                        log(&format!(
                            "closed {}  [{},{} {}x{}{}] \"{}\"",
                            t.exe,
                            s.normal.left,
                            s.normal.top,
                            s.normal.width(),
                            s.normal.height(),
                            if s.maximized { " max" } else { "" },
                            s.title
                        ));
                        self.store.push_closed(&t.key, s);
                        self.dirty = true;
                    }
                }
            }
            _ => {}
        }
    }

    fn tick(&mut self) {
        let busy: Vec<HWND> = self
            .wins
            .iter()
            .filter(|(_, t)| !matches!(t.phase, Phase::Live))
            .map(|(h, _)| *h)
            .collect();
        for h in busy {
            self.step(h);
        }
        let infos: Vec<WinInfo> = self
            .wins
            .iter()
            .filter(|(_, t)| !t.exe.is_empty())
            .map(|(h, t)| WinInfo { hwnd: *h, exe: &t.exe })
            .collect();
        self.content.tick(&infos);
    }

    fn step(&mut self, h: HWND) {
        if unsafe { IsWindow(h) } == 0 {
            self.wins.remove(&h);
            return;
        }
        let Some(t) = self.wins.get_mut(&h) else { return };
        match &mut t.phase {
            Phase::Live => {}
            Phase::Verifying { target, at, checks, reapplies } => {
                if *checks >= VERIFY_AT_MS.len() {
                    t.phase = Phase::Live;
                    self.refresh(h);
                    return;
                }
                if at.elapsed() < Duration::from_millis(VERIFY_AT_MS[*checks]) {
                    return;
                }
                *checks += 1;
                // A change of state (maximised <-> normal, or minimised) right
                // after a restore is the user, not the app: never undo it.
                if unsafe { IsIconic(h) } != 0 {
                    t.phase = Phase::Live;
                    return;
                }
                if let Some(cur) = read_slot(h) {
                    if cur.maximized != target.maximized {
                        log(&format!("  {}: user changed max state, leaving it", t.exe));
                        t.phase = Phase::Live;
                        self.refresh(h);
                        return;
                    }
                    if !cur.same_place(target) && *reapplies < MAX_REAPPLY && !mouse_down() {
                        *reapplies += 1;
                        log(&format!("  {} moved itself, re-applying ({})", t.exe, reapplies));
                        apply(h, target);
                    }
                }
            }
            Phase::Pending { since, title: ptitle, title_since, drag } => {
                let age = since.elapsed();
                if age > Duration::from_secs(8) {
                    self.wins.remove(&h);
                    return;
                }
                let visible = unsafe { IsWindowVisible(h) != 0 && IsIconic(h) == 0 };
                if !visible || is_cloaked(h) {
                    return;
                }
                let cur_title = title(h);
                if cur_title != *ptitle {
                    *ptitle = cur_title;
                    *title_since = Instant::now();
                    return;
                }
                let settled = age >= Duration::from_millis(400)
                    && title_since.elapsed() >= Duration::from_millis(300);
                let drag = *drag || mouse_down();
                let title_now = ptitle.clone();
                // Fast path: the title already names a window we saved (same
                // document / page), so there is nothing to wait for.
                let fast = !settled
                    && age >= Duration::from_millis(100)
                    && !title_now.is_empty()
                    && self.has_saved_title(h, &title_now);
                if !settled && !fast && age < Duration::from_millis(2500) {
                    return;
                }
                self.resolve_pending(h, &title_now, drag, age);
            }
        }
    }

    fn has_saved_title(&self, h: HWND, title: &str) -> bool {
        self.identify(h, title)
            .and_then(|(key, _)| self.store.apps.get(&key))
            .is_some_and(|v| v.iter().any(|s| s.title == title))
    }

    fn resolve_pending(&mut self, h: HWND, title_now: &str, drag: bool, age: Duration) {
        if !basic_ok(h) {
            self.wins.remove(&h);
            return;
        }
        let Some((key, exe)) = self.identify(h, title_now) else {
            if age > Duration::from_secs(4) {
                self.wins.remove(&h);
            }
            return;
        };
        let Some(cur) = read_slot(h) else {
            self.wins.remove(&h);
            return;
        };
        let occupied: Vec<Slot> = self
            .wins
            .iter()
            .filter(|(oh, o)| **oh != h && o.key == key)
            .map(|(_, o)| o.slot.clone())
            .collect();

        if !self.paused {
            let others: Vec<WinInfo> = self
                .wins
                .iter()
                .filter(|(oh, o)| **oh != h && !o.exe.is_empty())
                .map(|(oh, o)| WinInfo { hwnd: *oh, exe: &o.exe })
                .collect();
            self.content.on_window_ready(h, &exe, title_now, &others);
        }
        let hands_off = self.content.hands_off(&exe);
        if hands_off {
            log(&format!("skip {exe}: the app is restoring its own windows"));
        }
        let target = if self.paused || drag || hands_off {
            None
        } else {
            self.store.take_best(&key, title_now, &occupied)
        };

        let phase = match target {
            Some(tg) if !cur.same_place(&tg) => {
                log(&format!(
                    "restore {}  [{},{} {}x{}{}] -> [{},{} {}x{}{}] \"{}\"",
                    exe,
                    cur.normal.left,
                    cur.normal.top,
                    cur.normal.width(),
                    cur.normal.height(),
                    if cur.maximized { " max" } else { "" },
                    tg.normal.left,
                    tg.normal.top,
                    tg.normal.width(),
                    tg.normal.height(),
                    if tg.maximized { " max" } else { "" },
                    title_now
                ));
                apply(h, &tg);
                self.restores += 1;
                Phase::Verifying { target: tg, at: Instant::now(), checks: 0, reapplies: 0 }
            }
            Some(_) => Phase::Live, // already exactly where it was
            None => {
                if drag {
                    log(&format!("skip {exe}: user was dragging"));
                }
                Phase::Live
            }
        };
        let slot = match &phase {
            Phase::Verifying { target, .. } => target.clone(),
            _ => cur,
        };
        if let Some(t) = self.wins.get_mut(&h) {
            t.key = key;
            t.exe = exe;
            t.slot = slot;
            t.phase = phase;
        }
        self.dirty = true;
    }
}

// ---------------------------------------------------------------------------
// tray

fn tray_data(hwnd: HWND) -> NOTIFYICONDATAW {
    let mut nid: NOTIFYICONDATAW = unsafe { std::mem::zeroed() };
    nid.cbSize = std::mem::size_of::<NOTIFYICONDATAW>() as u32;
    nid.hWnd = hwnd;
    nid.uID = 1;
    nid
}

fn copy_w(dst: &mut [u16], s: &str) {
    let v: Vec<u16> = s.encode_utf16().take(dst.len() - 1).collect();
    dst[..v.len()].copy_from_slice(&v);
    dst[v.len()] = 0;
}

fn tray_add(hwnd: HWND, paused: bool) {
    unsafe {
        let mut nid = tray_data(hwnd);
        nid.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
        nid.uCallbackMessage = WM_TRAY;
        nid.hIcon = app_icon();
        copy_w(&mut nid.szTip, &tip_text(paused));
        Shell_NotifyIconW(NIM_ADD, &nid);
    }
}

fn tray_tip(hwnd: HWND, paused: bool) {
    unsafe {
        let mut nid = tray_data(hwnd);
        nid.uFlags = NIF_TIP;
        copy_w(&mut nid.szTip, &tip_text(paused));
        Shell_NotifyIconW(NIM_MODIFY, &nid);
    }
}

fn tray_balloon(hwnd: HWND, title: &str, text: &str) {
    unsafe {
        let mut nid = tray_data(hwnd);
        nid.uFlags = NIF_INFO;
        copy_w(&mut nid.szInfoTitle, title);
        copy_w(&mut nid.szInfo, text);
        Shell_NotifyIconW(NIM_MODIFY, &nid);
    }
}

fn tray_remove(hwnd: HWND) {
    unsafe {
        let nid = tray_data(hwnd);
        Shell_NotifyIconW(NIM_DELETE, &nid);
    }
}

fn tip_text(paused: bool) -> String {
    if paused {
        format!("{APP_NAME} (paused)")
    } else {
        format!("{APP_NAME}: remembering your windows")
    }
}

fn app_icon() -> HICON {
    unsafe {
        let hinst = GetModuleHandleW(null());
        let i = LoadIconW(hinst, 1 as *const u16);
        if i.is_null() {
            LoadIconW(null_mut(), IDI_APPLICATION)
        } else {
            i
        }
    }
}

fn show_menu(hwnd: HWND) {
    let (paused, apps, restores) =
        with_app(|a| (a.paused, a.store.app_count(), a.restores))
            .unwrap_or((false, 0, 0));
    let startup = startup_enabled();
    unsafe {
        let m = CreatePopupMenu();
        let add = |flags: u32, id: usize, text: &str| {
            AppendMenuW(m, flags, id, w(text).as_ptr());
        };
        add(
            MF_STRING | MF_GRAYED,
            0,
            &format!("{APP_NAME} {VERSION}  ·  {apps} apps saved  ·  {restores} restored"),
        );
        AppendMenuW(m, MF_SEPARATOR, 0, null());
        add(MF_STRING | if paused { MF_CHECKED } else { 0 }, CMD_PAUSE, "Pause restoring");
        add(MF_STRING | if startup { MF_CHECKED } else { 0 }, CMD_STARTUP, "Start with Windows");
        AppendMenuW(m, MF_SEPARATOR, 0, null());
        add(MF_STRING, CMD_HELP, "How it works / test steps…");
        add(MF_STRING, CMD_FEEDBACK, "Send feedback…");
        AppendMenuW(m, MF_SEPARATOR, 0, null());
        add(MF_STRING, CMD_IGNORE, "Leave some apps alone (ignore list)…");
        add(MF_STRING, CMD_FOLDER, "Open data folder");
        add(MF_STRING, CMD_FORGET, "Forget all saved positions…");
        AppendMenuW(m, MF_SEPARATOR, 0, null());
        add(MF_STRING, CMD_QUIT, "Quit");

        let mut pt: POINT = std::mem::zeroed();
        GetCursorPos(&mut pt);
        SetForegroundWindow(hwnd);
        let cmd = TrackPopupMenu(
            m,
            TPM_RETURNCMD | TPM_RIGHTBUTTON | TPM_NONOTIFY,
            pt.x,
            pt.y,
            0,
            hwnd,
            null(),
        );
        PostMessageW(hwnd, WM_NULL, 0, 0);
        DestroyMenu(m);
        if cmd > 0 {
            on_command(hwnd, cmd as usize);
        }
    }
}

const HELP_TEXT: &str = "WhereWasI is running. Its icon is in the system tray, by the clock (click ^ if you can't see it).

WHAT IT DOES
Close an app the normal way (the X). Open it again and it comes back as it was:
- Every app: same position, size, monitor, maximised or not.
- Chrome, Edge, Brave, Vivaldi, Opera: your tabs and windows come back.
- Firefox: your tabs and windows come back.
- Microsoft Store: back on the app page you were looking at.
- Word, Excel, PowerPoint: the documents you had open reopen.
- File Explorer: back in the folder you were in.

TRY IT (1 minute)
1. Open Chrome (or Edge or Firefox) with a few tabs. Move the window somewhere obvious.
2. Close it with the X.
3. Open it again from the taskbar or Start menu. Your tabs come back, in the same spot.
4. Same with the Microsoft Store: open any app's page, close the Store, reopen it.

GOOD TO KNOW
- It starts with Windows automatically, so there's nothing to remember.
- A browser may flash a blank New Tab for a moment before your tabs come back. That's normal.
- Apps running as administrator can't be moved (Windows blocks it).
- Right-click the tray icon to pause it, leave some apps alone, or send feedback.

Found a problem or have an idea? Right-click the tray icon > Send feedback.";

fn show_help(hwnd: HWND) {
    mb(hwnd, HELP_TEXT, MB_OK | MB_ICONINFORMATION);
}

fn send_feedback(hwnd: HWND) {
    let ok = mb(
        hwnd,
        "Your browser will open a short feedback form on GitHub (a free GitHub account is needed to submit).\n\n\
         The folder containing log.txt will also open. If something went wrong, drag log.txt into the form: \
         it only lists app names, window titles and positions.",
        MB_OKCANCEL | MB_ICONINFORMATION,
    );
    if ok != IDOK {
        return;
    }
    let nt = "SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion";
    let build = reg_get_str(HKEY_LOCAL_MACHINE, nt, "CurrentBuild").unwrap_or_default();
    let disp = reg_get_str(HKEY_LOCAL_MACHINE, nt, "DisplayVersion").unwrap_or_default();
    let monitors = unsafe { GetSystemMetrics(SM_CMONITORS) };
    let apps = with_app(|a| a.store.app_count()).unwrap_or(0);
    let body = format!(
        "**What happened?**\n\n\n**What did you expect instead?**\n\n\n**Which app(s)?**\n\n\n\
         ---\nWhereWasI {VERSION} · Windows {disp} (build {build}) · {monitors} monitor(s) · {apps} apps saved\n\
         _If something went wrong, drag log.txt in here._"
    );
    let url = format!(
        "{REPO_URL}/issues/new?title={}&body={}",
        url_encode("WhereWasI feedback: "),
        url_encode(&body)
    );
    shell_open(&url, None);
    shell_open("explorer.exe", Some(&format!("/select,\"{}\"", log_path().display())));
}

fn open_ignore_list() {
    let p = ignore_path();
    if !p.exists() {
        let _ = std::fs::write(
            &p,
            "# Apps WhereWasI should leave alone, one per line, e.g.\r\n\
             # spotify.exe\r\n\
             # vlc\r\n\
             # Save this file and it takes effect within a few seconds.\r\n",
        );
    }
    shell_open("notepad.exe", Some(&format!("\"{}\"", p.display())));
}

fn on_command(hwnd: HWND, cmd: usize) {
    match cmd {
        CMD_PAUSE => {
            if let Some(p) = with_app(|a| {
                a.paused = !a.paused;
                a.paused
            }) {
                tray_tip(hwnd, p);
                log(if p { "paused" } else { "resumed" });
            }
        }
        CMD_STARTUP => set_startup(!startup_enabled()),
        CMD_HELP => show_help(hwnd),
        CMD_FEEDBACK => send_feedback(hwnd),
        CMD_FOLDER => shell_open(&data_dir().display().to_string(), None),
        CMD_IGNORE => open_ignore_list(),
        CMD_FORGET => {
            if mb(
                hwnd,
                "Forget every saved window position?\n\nWindows that are open now will be remembered again from here on.",
                MB_YESNO | MB_ICONWARNING,
            ) == IDYES
            {
                with_app(|a| {
                    a.store = Store::new();
                    a.dirty = true;
                    a.save(true);
                });
                log("forgot all positions");
            }
        }
        CMD_QUIT => unsafe {
            DestroyWindow(hwnd);
        },
        _ => {}
    }
}

// ---------------------------------------------------------------------------
// window procedure, hooks, entry point

unsafe extern "system" fn win_event(
    _hook: HWINEVENTHOOK,
    event: u32,
    hwnd: HWND,
    id_object: i32,
    id_child: i32,
    _thread: u32,
    _time: u32,
) {
    // Only whole windows (OBJID_WINDOW = 0, CHILDID_SELF = 0).
    if hwnd.is_null() || id_object != 0 || id_child != 0 {
        return;
    }
    QUEUE.with(|q| q.borrow_mut().push_back((event, hwnd)));
    if !POSTED.with(|p| p.replace(true)) {
        PostMessageW(MAIN.with(|m| m.get()), WM_EVENTS, 0, 0);
    }
}

fn drain_events() {
    POSTED.with(|p| p.set(false));
    let batch: Vec<(u32, HWND)> = QUEUE.with(|q| q.borrow_mut().drain(..).collect());
    if batch.is_empty() {
        return;
    }
    let done = with_app(|a| {
        for (ev, h) in &batch {
            a.on_event(*ev, *h);
        }
    });
    if done.is_none() {
        // State busy (modal loop): put them back and try again shortly.
        QUEUE.with(|q| {
            let mut q = q.borrow_mut();
            for e in batch.into_iter().rev() {
                q.push_front(e);
            }
        });
        POSTED.with(|p| p.set(true));
        unsafe { PostMessageW(MAIN.with(|m| m.get()), WM_EVENTS, 0, 0) };
    }
}

unsafe extern "system" fn wndproc(hwnd: HWND, msg: u32, wp: WPARAM, lp: LPARAM) -> LRESULT {
    match msg {
        WM_EVENTS => {
            drain_events();
            0
        }
        WM_TIMER => {
            match wp {
                TIMER_TICK => {
                    drain_events();
                    with_app(|a| a.tick());
                }
                TIMER_SAVE => {
                    with_app(|a| {
                        a.reload_ignore();
                        a.save(false);
                    });
                }
                _ => {}
            }
            0
        }
        WM_TRAY => {
            match lp as u32 {
                WM_RBUTTONUP | WM_CONTEXTMENU | WM_LBUTTONUP => show_menu(hwnd),
                _ => {}
            }
            0
        }
        WM_SHOWHELP => {
            show_help(hwnd);
            0
        }
        WM_QUERYENDSESSION => {
            with_app(|a| a.save(true));
            1
        }
        WM_ENDSESSION => {
            with_app(|a| a.save(true));
            0
        }
        WM_DESTROY => {
            with_app(|a| a.save(true));
            HOOKS.with(|hs| {
                for h in hs.borrow_mut().drain(..) {
                    UnhookWinEvent(h);
                }
            });
            tray_remove(hwnd);
            log("quit");
            PostQuitMessage(0);
            0
        }
        _ => {
            let tc = with_app(|a| a.msg_taskbar_created).unwrap_or(0);
            if tc != 0 && msg == tc {
                // Explorer restarted: the tray icon must be added again.
                let paused = with_app(|a| a.paused).unwrap_or(false);
                tray_add(hwnd, paused);
                return 0;
            }
            DefWindowProcW(hwnd, msg, wp, lp)
        }
    }
}

pub fn run() {
    std::panic::set_hook(Box::new(|info| log(&format!("PANIC: {info}"))));

    unsafe {
        SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);

        // One copy only. Launching it again just shows the instructions.
        let _mutex = CreateMutexW(null(), 0, w("Local\\WhereWasI.SingleInstance").as_ptr());
        if GetLastError() == ERROR_ALREADY_EXISTS {
            let other = FindWindowW(w(WND_CLASS).as_ptr(), null());
            if !other.is_null() {
                PostMessageW(other, WM_SHOWHELP, 0, 0);
            }
            return;
        }

        let hinst = GetModuleHandleW(null());
        let class = w(WND_CLASS);
        let mut wc: WNDCLASSEXW = std::mem::zeroed();
        wc.cbSize = std::mem::size_of::<WNDCLASSEXW>() as u32;
        wc.lpfnWndProc = Some(wndproc);
        wc.hInstance = hinst;
        wc.lpszClassName = class.as_ptr();
        wc.hIcon = app_icon();
        RegisterClassExW(&wc);

        // Hidden top-level window (not message-only, so it receives the
        // TaskbarCreated broadcast when Explorer restarts).
        let hwnd = CreateWindowExW(
            WS_EX_TOOLWINDOW,
            class.as_ptr(),
            w(APP_NAME).as_ptr(),
            WS_POPUP,
            0,
            0,
            0,
            0,
            null_mut(),
            null_mut(),
            hinst,
            null(),
        );
        if hwnd.is_null() {
            log("could not create main window");
            return;
        }
        MAIN.with(|m| m.set(hwnd));

        log(&format!("start {APP_NAME} {VERSION}"));
        let mut app = App {
            store: load_store(),
            wins: HashMap::new(),
            paused: false,
            dirty: false,
            ignore: HashSet::new(),
            ignore_mtime: None,
            own_pid: GetCurrentProcessId(),
            msg_taskbar_created: RegisterWindowMessageW(w("TaskbarCreated").as_ptr()),
            restores: 0,
            content: Content::new(),
        };
        app.reload_ignore();
        app.adopt_existing();
        app.dirty = true;
        APP.with(|a| *a.borrow_mut() = Some(app));

        tray_add(hwnd, false);

        let flags = WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS;
        for (lo, hi) in [
            (EV_MOVESIZESTART, EV_MOVESIZEEND),
            (EV_MINIMIZESTART, EV_MINIMIZEEND),
            (EV_DESTROY, EV_HIDE),
            (EV_LOCATIONCHANGE, EV_NAMECHANGE),
            (EV_CLOAKED, EV_UNCLOAKED),
        ] {
            let h = SetWinEventHook(lo, hi, null_mut(), Some(win_event), 0, 0, flags);
            if h.is_null() {
                log(&format!("hook {lo:#x}-{hi:#x} failed"));
            } else {
                HOOKS.with(|hs| hs.borrow_mut().push(h));
            }
        }

        SetTimer(hwnd, TIMER_TICK, 50, None);
        SetTimer(hwnd, TIMER_SAVE, 2000, None);

        // First run: show the instructions once.
        let flag = data_dir().join("welcomed");
        if !flag.exists() {
            let _ = std::fs::write(&flag, VERSION);
            if !startup_enabled() {
                set_startup(true);
            }
            tray_balloon(hwnd, "WhereWasI is running", "It now remembers where your windows go.");
            PostMessageW(hwnd, WM_SHOWHELP, 0, 0);
        }

        let mut msg: MSG = std::mem::zeroed();
        while GetMessageW(&mut msg, null_mut(), 0, 0) > 0 {
            TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }
    }
}
