//! Pure, testable pieces of "what was on screen" restore: reading a Store
//! page from its accessibility tree, finding its Store id, Office window
//! titles and recent-file entries, and recognising a browser's blank start.

use serde::{Deserialize, Serialize};

/// One element from an app's accessibility (UI Automation) tree.
#[derive(Clone, Debug, PartialEq)]
pub struct UiItem {
    pub name: String,
    pub kind: UiKind,
    pub left: i32,
    pub top: i32,
    pub right: i32,
    pub bottom: i32,
    /// UIA heading level: 0 = none, 1..9 = H1..H9.
    pub heading: i32,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum UiKind {
    Text,
    Button,
    Link,
    Other,
}

impl UiItem {
    fn height(&self) -> i32 {
        self.bottom - self.top
    }
}

/// The product a Microsoft Store window is showing, if it is a product page.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct StorePage {
    pub title: String,
    #[serde(default)]
    pub publisher: String,
    #[serde(default)]
    pub product_id: String,
}

const ACTION_BUTTONS: &[&str] = &[
    "get", "install", "open", "update", "free", "buy", "free trial", "play", "launch", "see system requirements",
    "installed", "owned",
];

fn is_action_button(i: &UiItem) -> bool {
    if i.kind != UiKind::Button {
        return false;
    }
    let n = i.name.trim().to_lowercase();
    ACTION_BUTTONS.contains(&n.as_str())
        || n.starts_with('£')
        || n.starts_with('$')
        || n.starts_with('€')
        || n.starts_with("get ")
        || n.starts_with("install ")
}

/// Signs that the page is a product detail page, not the home/browse page.
fn has_product_signals(items: &[UiItem]) -> bool {
    items.iter().any(|i| {
        let n = i.name.to_lowercase();
        n.ends_with(" ratings")
            || n.ends_with(" rating")
            || n == "ratings and reviews"
            || n == "screenshots"
            || n == "description"
            || n == "system requirements"
            || n.contains("parental control info")
    })
}

/// Work out which product page a Store window shows from its UI elements.
/// Returns None for the home page or anything that isn't a product page.
pub fn store_page_from_ui(items: &[UiItem]) -> Option<StorePage> {
    if !has_product_signals(items) {
        return None;
    }
    // 1. The page's main heading, when the app marks it as H1.
    let mut title: Option<&UiItem> = items
        .iter()
        .filter(|i| i.kind == UiKind::Text && i.heading == 1 && !i.name.trim().is_empty())
        .min_by_key(|i| i.top);

    // 2. Otherwise: the largest text above the Get/Install button.
    if title.is_none() {
        let button = items.iter().filter(|i| is_action_button(i)).min_by_key(|i| i.top)?;
        title = items
            .iter()
            .filter(|i| {
                i.kind == UiKind::Text
                    && !i.name.trim().is_empty()
                    && i.bottom <= button.top + 2
                    && button.top - i.bottom < 400
                    && i.right > button.left - 50
                    && i.left < button.right + 900
            })
            .max_by(|a, b| a.height().cmp(&b.height()).then(b.top.cmp(&a.top)));
    }
    let title = title?;
    let t = title.name.trim().to_string();
    if t.len() < 2 || t.eq_ignore_ascii_case("microsoft store") {
        return None;
    }
    // Publisher: the first link (or text) right under the title.
    let publisher = items
        .iter()
        .filter(|i| {
            (i.kind == UiKind::Link || i.kind == UiKind::Text)
                && i.top >= title.bottom - 2
                && i.top - title.bottom < 60
                && (i.left - title.left).abs() < 40
                && i.name.trim() != t
        })
        .min_by_key(|i| i.top)
        .map(|i| i.name.trim().to_string())
        .unwrap_or_default();
    Some(StorePage { title: t, publisher, product_id: String::new() })
}

/// Pick the Store product id for `name` from a Store catalogue search
/// response (the same service winget's "msstore" source uses).
pub fn product_id_from_search(json: &str, name: &str, publisher: &str) -> Option<String> {
    let v: serde_json::Value = serde_json::from_str(json).ok()?;
    let data = v.get("Data")?.as_array()?;
    let items: Vec<(String, String, String)> = data
        .iter()
        .filter_map(|d| {
            Some((
                d.get("PackageIdentifier")?.as_str()?.to_string(),
                d.get("PackageName")?.as_str().unwrap_or("").to_string(),
                d.get("Publisher")?.as_str().unwrap_or("").to_string(),
            ))
        })
        .collect();
    let n = name.trim().to_lowercase();
    let p = publisher.trim().to_lowercase();
    let same_name = |i: &&(String, String, String)| i.1.trim().to_lowercase() == n;
    let same_pub = |i: &&(String, String, String)| !p.is_empty() && i.2.trim().to_lowercase() == p;
    items
        .iter()
        .find(|i| same_name(i) && same_pub(i))
        .or_else(|| items.iter().find(same_name))
        .or_else(|| items.iter().find(same_pub))
        .map(|i| i.0.clone())
}

/// Office apps WhereWasI knows how to reopen documents for.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum OfficeApp {
    Word,
    Excel,
    PowerPoint,
}

impl OfficeApp {
    pub fn from_exe(exe: &str) -> Option<Self> {
        match exe {
            "winword.exe" => Some(OfficeApp::Word),
            "excel.exe" => Some(OfficeApp::Excel),
            "powerpnt.exe" => Some(OfficeApp::PowerPoint),
            _ => None,
        }
    }
    pub fn protocol(self) -> &'static str {
        match self {
            OfficeApp::Word => "ms-word",
            OfficeApp::Excel => "ms-excel",
            OfficeApp::PowerPoint => "ms-powerpoint",
        }
    }
    pub fn reg_name(self) -> &'static str {
        match self {
            OfficeApp::Word => "Word",
            OfficeApp::Excel => "Excel",
            OfficeApp::PowerPoint => "PowerPoint",
        }
    }
}

/// "Report.docx - Word" / "Budget - Excel" / "Deck - Compatibility Mode - PowerPoint"
/// -> the document's name. None for the app's start screen ("Word").
pub fn office_doc_from_title(title: &str, app: OfficeApp) -> Option<String> {
    let suffix = format!(" - {}", app.reg_name());
    let t = title.trim();
    let mut name = t.strip_suffix(&suffix)?.trim().to_string();
    for tag in [" - Compatibility Mode", " - Saved", " - Saving...", " - Read-Only", " - AutoRecovered",
        " - Protected View", " - Saved to this PC", " - Last Modified"]
    {
        if let Some(i) = name.find(tag) {
            name.truncate(i);
        }
    }
    let name = name.trim().trim_end_matches(" •").trim().to_string();
    if name.is_empty() {
        return None;
    }
    // New, never-saved documents have no file to reopen.
    let lower = name.to_lowercase();
    for blank in ["document", "book", "presentation"] {
        if lower.strip_prefix(blank).is_some_and(|r| !r.is_empty() && r.chars().all(|c| c.is_ascii_digit())) {
            return None;
        }
    }
    Some(name)
}

/// An Office "File MRU" registry value: "[F00000000][T01DA...][O00000000]*C:\path\file.docx"
pub fn path_from_mru_value(v: &str) -> Option<String> {
    let p = v.rsplit_once('*').map(|(_, p)| p).unwrap_or(v).trim();
    (p.contains('\\') || p.starts_with("http")).then(|| p.to_string())
}

/// Does `path` name the document shown as `doc` in a title bar?
pub fn path_matches_doc(path: &str, doc: &str) -> bool {
    let file = path.rsplit(['\\', '/']).next().unwrap_or(path);
    let d = doc.to_lowercase();
    let f = file.to_lowercase();
    f == d || f.rsplit_once('.').map(|(stem, _)| stem) == Some(d.as_str())
}

/// Chromium-based browsers WhereWasI restores the session of.
pub const CHROMIUM_EXES: &[&str] = &["chrome.exe", "msedge.exe", "brave.exe", "vivaldi.exe", "opera.exe", "chromium.exe"];

/// Is this the title of a browser showing only its blank start page?
pub fn is_blank_browser_title(title: &str) -> bool {
    let t = title.trim().to_lowercase();
    ["new tab", "start page", "speed dial", "new page", "nouvel onglet", "neuer tab", "nueva pestaña", "nuova scheda"]
        .iter()
        .any(|p| t.starts_with(p))
        || t == "google chrome"
        || t == "microsoft edge"
        || t == "brave"
}

#[cfg(test)]
mod tests {
    use super::*;

    fn it(name: &str, kind: UiKind, l: i32, t: i32, r: i32, b: i32) -> UiItem {
        UiItem { name: name.into(), kind, left: l, top: t, right: r, bottom: b, heading: 0 }
    }

    /// Layout of the ChatGPT product page from the tester's screenshot.
    fn chatgpt_page() -> Vec<UiItem> {
        vec![
            it("Microsoft Store", UiKind::Text, 437, 436, 540, 455),
            it("Search apps, games, and more", UiKind::Other, 650, 432, 1210, 466),
            it("Home", UiKind::Button, 350, 480, 415, 535),
            it("ChatGPT", UiKind::Text, 655, 575, 805, 612),
            it("OpenAI", UiKind::Link, 655, 621, 712, 640),
            it("3.9", UiKind::Text, 655, 652, 680, 670),
            it("132 ratings", UiKind::Text, 715, 652, 795, 670),
            it("Developer tools", UiKind::Link, 811, 652, 925, 670),
            it("Uses AI features", UiKind::Text, 568, 700, 690, 720),
            it("Get", UiKind::Button, 528, 808, 763, 868),
            it("Parental Control Info", UiKind::Link, 528, 878, 660, 895),
            it("Screenshots", UiKind::Text, 556, 1015, 660, 1037),
        ]
    }

    #[test]
    fn reads_product_page_without_heading_info() {
        let p = store_page_from_ui(&chatgpt_page()).unwrap();
        assert_eq!(p.title, "ChatGPT");
        assert_eq!(p.publisher, "OpenAI");
    }

    #[test]
    fn heading_level_wins_when_present() {
        let mut v = chatgpt_page();
        v[3].heading = 1;
        v[8].bottom = 760; // make a bigger decoy text
        assert_eq!(store_page_from_ui(&v).unwrap().title, "ChatGPT");
    }

    #[test]
    fn home_page_is_not_a_product_page() {
        // Home: hero banner with an Instagram "Get" button, but no ratings,
        // screenshots or description.
        let v = vec![
            it("Microsoft Store", UiKind::Text, 380, 316, 495, 335),
            it("Instagram", UiKind::Text, 505, 610, 685, 650),
            it("Download today", UiKind::Text, 505, 660, 655, 680),
            it("Get", UiKind::Button, 508, 710, 675, 755),
            it("ChatGPT", UiKind::Text, 505, 1225, 615, 1255),
        ];
        assert_eq!(store_page_from_ui(&v), None);
    }

    #[test]
    fn store_search_json() {
        let j = r#"{"Data":[{"PackageIdentifier":"9N8CJ4W95TBZ","PackageName":"ChatGPT (Beta)","Publisher":"OpenAI"},
                            {"PackageIdentifier":"9PLM9XGG6VKS","PackageName":"ChatGPT","Publisher":"OpenAI"}]}"#;
        assert_eq!(product_id_from_search(j, "ChatGPT", "OpenAI").as_deref(), Some("9PLM9XGG6VKS"));
        assert_eq!(product_id_from_search(j, "chatgpt", "").as_deref(), Some("9PLM9XGG6VKS"));
        assert_eq!(product_id_from_search(j, "Other", "OpenAI").as_deref(), Some("9N8CJ4W95TBZ"));
        assert_eq!(product_id_from_search(j, "Other", "Nobody"), None);
        assert_eq!(product_id_from_search("{}", "x", "y"), None);
    }

    #[test]
    fn office_titles() {
        let w = OfficeApp::Word;
        assert_eq!(office_doc_from_title("Report.docx - Word", w).as_deref(), Some("Report.docx"));
        assert_eq!(office_doc_from_title("Report - Compatibility Mode - Word", w).as_deref(), Some("Report"));
        assert_eq!(office_doc_from_title("Word", w), None);
        assert_eq!(office_doc_from_title("Document1 - Word", w), None);
        assert_eq!(office_doc_from_title("Budget 2026 - Excel", OfficeApp::Excel).as_deref(), Some("Budget 2026"));
        assert_eq!(office_doc_from_title("Book1 - Excel", OfficeApp::Excel), None);
    }

    #[test]
    fn mru_values() {
        let v = "[F00000000][T01DB1234ABCD5678][O00000000]*C:\\Users\\me\\Documents\\Report.docx";
        let p = path_from_mru_value(v).unwrap();
        assert_eq!(p, "C:\\Users\\me\\Documents\\Report.docx");
        assert!(path_matches_doc(&p, "Report"));
        assert!(path_matches_doc(&p, "Report.docx"));
        assert!(!path_matches_doc(&p, "Rep"));
    }

    #[test]
    fn blank_browser_titles() {
        assert!(is_blank_browser_title("New Tab - Google Chrome"));
        assert!(is_blank_browser_title("New tab - Microsoft Edge"));
        assert!(!is_blank_browser_title("Example Domain - Google Chrome"));
    }
}
