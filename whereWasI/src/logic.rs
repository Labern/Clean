//! Platform-independent core: what a saved window position is, and which saved
//! position a newly opened window should get. Kept free of Win32 so it can be
//! unit-tested on any host.

use serde::{Deserialize, Serialize};
use std::collections::HashMap;

/// Most saved positions kept per app (for apps with several windows).
pub const MAX_SLOTS_PER_APP: usize = 12;

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Rect {
    pub left: i32,
    pub top: i32,
    pub right: i32,
    pub bottom: i32,
}

impl Rect {
    pub fn width(&self) -> i32 {
        self.right - self.left
    }
    pub fn height(&self) -> i32 {
        self.bottom - self.top
    }
    pub fn is_usable(&self) -> bool {
        self.width() >= 120 && self.height() >= 60
    }
    pub fn near(&self, o: &Rect, tol: i32) -> bool {
        (self.left - o.left).abs() <= tol
            && (self.top - o.top).abs() <= tol
            && (self.right - o.right).abs() <= tol
            && (self.bottom - o.bottom).abs() <= tol
    }
}

/// One remembered window: its restored ("normal") rectangle in workspace
/// coordinates, whether it was maximized, and a little context for matching.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Slot {
    pub normal: Rect,
    pub maximized: bool,
    #[serde(default)]
    pub title: String,
    #[serde(default)]
    pub monitor: String,
    #[serde(default)]
    pub ts: u64,
}

impl Slot {
    /// Same on-screen result (ignores title/monitor/time).
    pub fn same_place(&self, o: &Slot) -> bool {
        self.maximized == o.maximized && self.normal.near(&o.normal, 2)
    }
}

/// Saved positions of closed windows, per app key, newest first.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
pub struct Store {
    #[serde(default)]
    pub version: u32,
    #[serde(default)]
    pub apps: HashMap<String, Vec<Slot>>,
}

impl Store {
    pub fn new() -> Self {
        Store { version: 1, apps: HashMap::new() }
    }

    /// Remember a window that just closed.
    pub fn push_closed(&mut self, key: &str, slot: Slot) {
        if !slot.normal.is_usable() {
            return;
        }
        let v = self.apps.entry(key.to_string()).or_default();
        // An identical position already saved is replaced, not duplicated.
        v.retain(|s| !s.same_place(&slot));
        v.insert(0, slot);
        v.truncate(MAX_SLOTS_PER_APP);
    }

    /// Pick (and remove) the saved position a newly opened window should get.
    ///
    /// * Prefer a saved window with exactly the same title (e.g. the same Word
    ///   document, or the same browser page), newest first.
    /// * Otherwise take the most recently closed one.
    /// * Never pick a position that another open window of the same app
    ///   already occupies, so new windows don't stack exactly on top.
    pub fn take_best(&mut self, key: &str, title: &str, occupied: &[Slot]) -> Option<Slot> {
        let v = self.apps.get_mut(key)?;
        let free = |s: &Slot| !occupied.iter().any(|o| o.same_place(s));
        let idx = (!title.is_empty())
            .then(|| v.iter().position(|s| s.title == title && free(s)))
            .flatten()
            .or_else(|| v.iter().position(|s| free(s)))?;
        Some(v.remove(idx))
    }

    /// Remove a saved position matching a window that is already open (used at
    /// start-up so a window that is already in place doesn't leave a twin).
    pub fn claim_matching(&mut self, key: &str, slot: &Slot) {
        if let Some(v) = self.apps.get_mut(key) {
            if let Some(i) = v.iter().position(|s| s.same_place(slot)) {
                v.remove(i);
            }
        }
    }

    /// The store as it should be written to disk: closed windows plus the
    /// windows open right now (so a crash, kill or shutdown loses nothing).
    pub fn snapshot_with<'a>(&self, open: impl Iterator<Item = (&'a str, &'a Slot)>) -> Store {
        let mut out = self.clone();
        let mut open: Vec<_> = open.collect();
        // Oldest first, so push_closed leaves the newest at the front.
        open.sort_by_key(|(_, s)| s.ts);
        for (k, s) in open {
            out.push_closed(k, s.clone());
        }
        out.version = 1;
        out
    }

    pub fn app_count(&self) -> usize {
        self.apps.values().filter(|v| !v.is_empty()).count()
    }
}

/// Builds the key identifying "the same app": executable name plus window
/// class (so e.g. Chrome's browser windows and its dialogs are kept apart).
pub fn app_key(exe: &str, class: &str) -> String {
    format!("{}|{}", exe.to_ascii_lowercase(), stable_class(class))
}

/// Some frameworks generate a different window class name on every launch;
/// reduce those to their stable part so the app is recognised next time.
///  - WinForms: `WindowsForms10.Window.8.app.0.141b42a_r6_ad1`
///  - WPF:      `HwndWrapper[App.exe;;3f2c...guid]`
///  - MFC:      `Afx:00400000:8:00010003:00000000:00000000`
///  - ATL:      `ATL:00007FF6A1B2C3D0`
pub fn stable_class(class: &str) -> &str {
    if let Some(i) = class.find(".app.") {
        if class.starts_with("WindowsForms") {
            return &class[..i];
        }
    }
    if let Some(i) = class.find('[') {
        if class.starts_with("HwndWrapper") {
            return &class[..i];
        }
    }
    if class.starts_with("Afx:") {
        return "Afx";
    }
    if class.starts_with("ATL:") {
        return "ATL";
    }
    class
}

#[cfg(test)]
mod tests {
    use super::*;

    fn slot(l: i32, t: i32, title: &str, ts: u64) -> Slot {
        Slot {
            normal: Rect { left: l, top: t, right: l + 800, bottom: t + 600 },
            maximized: false,
            title: title.into(),
            monitor: String::new(),
            ts,
        }
    }

    #[test]
    fn newest_closed_wins_without_title_match() {
        let mut s = Store::new();
        s.push_closed("chrome.exe|W", slot(0, 0, "a", 1));
        s.push_closed("chrome.exe|W", slot(100, 100, "b", 2));
        let got = s.take_best("chrome.exe|W", "zzz", &[]).unwrap();
        assert_eq!(got.normal.left, 100);
        assert_eq!(s.apps["chrome.exe|W"].len(), 1);
    }

    #[test]
    fn title_match_beats_recency() {
        let mut s = Store::new();
        s.push_closed("winword.exe|OpusApp", slot(0, 0, "Report.docx - Word", 1));
        s.push_closed("winword.exe|OpusApp", slot(500, 0, "Notes.docx - Word", 2));
        let got = s.take_best("winword.exe|OpusApp", "Report.docx - Word", &[]).unwrap();
        assert_eq!(got.normal.left, 0);
    }

    #[test]
    fn occupied_positions_are_skipped() {
        let mut s = Store::new();
        s.push_closed("k", slot(0, 0, "", 1));
        s.push_closed("k", slot(300, 0, "", 2));
        let occ = [slot(300, 0, "", 0)];
        assert_eq!(s.take_best("k", "", &occ).unwrap().normal.left, 0);
        assert!(s.take_best("k", "", &occ).is_none());
    }

    #[test]
    fn duplicates_collapse_and_cap() {
        let mut s = Store::new();
        for i in 0..30 {
            s.push_closed("k", slot((i % 20) * 10, 0, "", i as u64));
        }
        assert!(s.apps["k"].len() <= MAX_SLOTS_PER_APP);
        s.push_closed("k", slot(0, 0, "", 99));
        let zeros = s.apps["k"].iter().filter(|x| x.normal.left == 0).count();
        assert_eq!(zeros, 1);
    }

    #[test]
    fn snapshot_includes_open_windows_newest_first() {
        let mut s = Store::new();
        s.push_closed("k", slot(0, 0, "", 1));
        let open = slot(200, 0, "", 5);
        let snap = s.snapshot_with(std::iter::once(("k", &open)));
        assert_eq!(snap.apps["k"][0].normal.left, 200);
        assert_eq!(snap.apps["k"].len(), 2);
        // original untouched
        assert_eq!(s.apps["k"].len(), 1);
    }

    #[test]
    fn tiny_rects_are_ignored() {
        let mut s = Store::new();
        let mut t = slot(0, 0, "", 1);
        t.normal.right = 10;
        s.push_closed("k", t);
        assert!(s.apps.get("k").map_or(true, |v| v.is_empty()));
    }

    #[test]
    fn generated_class_names_are_stable() {
        assert_eq!(
            app_key("PowerShell.exe", "WindowsForms10.Window.8.app.0.141b42a_r6_ad1"),
            "powershell.exe|WindowsForms10.Window.8"
        );
        assert_eq!(app_key("a.exe", "HwndWrapper[a.exe;;9b1d-guid]"), "a.exe|HwndWrapper");
        assert_eq!(app_key("b.exe", "Afx:00400000:8:00010003:0:0"), "b.exe|Afx");
        assert_eq!(app_key("c.exe", "ATL:00007FF6A1B2C3D0"), "c.exe|ATL");
        assert_eq!(app_key("chrome.exe", "Chrome_WidgetWin_1"), "chrome.exe|Chrome_WidgetWin_1");
    }

    #[test]
    fn roundtrip_json() {
        let mut s = Store::new();
        s.push_closed("k", slot(1, 2, "x", 3));
        let j = serde_json::to_string(&s).unwrap();
        let back: Store = serde_json::from_str(&j).unwrap();
        assert_eq!(back.apps["k"][0], s.apps["k"][0]);
    }
}
