// Focus — Super Smart Search (SSS).
//
// One key from anywhere, a few letters, Return: the exact window or browser tab comes forward.
//
// What it reads, and how:
//   · Every open window of every app — the Accessibility API (names, and bringing one forward). Needs the
//     Accessibility permission; without it SSS still lists the open apps.
//   · Every tab in Safari and the Chrome family — each browser's own scripting (name, address, switch to it).
//     macOS asks once per browser ("Focus wants to control Google Chrome").
//   · How recently each was used — the window server's front-to-back order (no permission needed).
// Nothing is stored and nothing leaves the Mac: the list is rebuilt each time the search opens.
//
// KNOWN GAPS (stated, not hidden): Firefox and Arc have no tab scripting SSS can use, so they give windows only
// (a Firefox window is named after its current tab). Tabs inside other apps (Terminal, editors) are found by their
// window's name only.
import AppKit
import SwiftUI
import ApplicationServices
import Carbon.HIToolbox
import UniformTypeIdentifiers

// MARK: one thing you can jump to

struct SSSItem: Identifiable, Equatable {
    enum Kind: Int { case tab, window, app, place, web }    // place: on the Mac but not open (Open Anything); web: search the web
    var id: String
    var kind: Kind
    var title: String                                           // the window's or tab's name
    var app: String                                             // the app's name
    var bundle: String
    var pid: pid_t
    var path: String                                            // the app's bundle, for its icon
    var url = ""                                                // tabs: the address
    var window = 0                                              // tabs: the browser's own id for the window
    var tab = 0                                                 // tabs: its place in that window, from 1
    var order = 0                                               // 0 = in front right now; larger = used longer ago
    var text = ""                                               // what it says inside (a page's text, a window's), when it could be read
    var grep = ""                                               // the same, folded for searching
    var heading = ""                                            // a page's own main heading, when it could be read
    var secret = false                                          // a private (incognito) tab: its contents are never read
    var windowName = ""                                         // the name its window was given (Chrome's Name Window…, or one given in the bar)
    /// The first part of a window's name, "Summary | Tab | Tab…" → "Summary".
    var windowSummary: String { windowName.components(separatedBy: " | ").first?.trimmingCharacters(in: .whitespaces) ?? "" }
    /// The address without its scheme, "www." or path: what people call the site.
    var host: String {
        guard let h = URLComponents(string: url)?.host else { return "" }
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }
}

// MARK: the search — pure, so it can be tested without opening anything

enum SSSRank {
    static func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil).lowercased() }
    /// The words of a name: split at anything that isn't a letter or digit, and at camelCase humps (so "GitHub" also
    /// answers to "hub").
    static func words(_ s: String) -> [String] {
        var out: [String] = [], cur = "", prevLower = false
        for ch in s {
            if ch.isLetter || ch.isNumber {
                if ch.isUppercase && prevLower && !cur.isEmpty { out.append(cur); cur = "" }
                cur.append(ch); prevLower = ch.isLowercase
            } else { if !cur.isEmpty { out.append(cur); cur = "" }; prevLower = false }
        }
        if !cur.isEmpty { out.append(cur) }
        var folded = out.map(fold)
        let whole = fold(s).split { !($0.isLetter || $0.isNumber) }.map(String.init)       // "github" as one word too
        for w in whole where !folded.contains(w) { folded.append(w) }
        return folded
    }
    /// Edits between two short words (insert, delete, replace, or two neighbours swapped), stopping early past `limit`.
    static func edits(_ a: String, _ b: String, limit: Int) -> Int {
        let x = Array(a), y = Array(b)
        if abs(x.count - y.count) > limit { return limit + 1 }
        if x.isEmpty { return y.count }; if y.isEmpty { return x.count }
        var prev2 = [Int](repeating: 0, count: y.count + 1), prev = Array(0...y.count), cur = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            cur[0] = i; var low = cur[0]
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
                if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] { cur[j] = min(cur[j], prev2[j - 2] + 1) }
                low = min(low, cur[j])
            }
            if low > limit { return limit + 1 }
            prev2 = prev; prev = cur
        }
        return prev[y.count]
    }
    /// How well one typed word fits one name (0 = not at all, 100 = it is one of its words).
    static func fit(_ t: String, _ ws: [String]) -> Double {
        var best = 0.0
        let n = t.count, slack = n >= 8 ? 2 : n >= 4 ? 1 : 0
        for (i, w) in ws.enumerated() {
            let late = Double(min(i, 8)) * 0.5                                  // earlier words count a little more
            if w == t { best = max(best, 100 - late) }
            else if w.hasPrefix(t) { best = max(best, 88 - late - Double(min(w.count - n, 10)) * 0.3) }
            else if n >= 2, w.contains(t) { best = max(best, 66 - late) }
            else if slack > 0, best < 52 {                                      // a slip of the fingers
                if edits(t, w, limit: slack) <= slack || (w.count > n && edits(t, String(w.prefix(n)), limit: slack) <= slack) { best = max(best, 52 - late) }
            }
        }
        if best < 72, n >= 2 {                                                  // initials: "gpr" for GitHub Pull Requests
            let initials = String(ws.compactMap(\.first))
            if initials.contains(t) { best = max(best, 72) }
        }
        if best == 0, n >= 3 {                                                  // letters in order, starting a word, close together
            for w in ws where w.first == t.first {
                var it = t.makeIterator(), want = it.next(), span = 0, done = false
                for ch in w { span += 1; if ch == want { want = it.next(); if want == nil { done = true; break } } }
                if done, span <= n * 2 { best = max(best, 40); break }
            }
        }
        return best
    }
    /// A typed word found in what the thing says inside. Three letters or more, as written (no guessing at typos in a
    /// whole page), and always worth less than a match in the name.
    static func inside(_ t: String, _ grep: String) -> Double {
        guard t.count >= 3, let r = grep.range(of: t) else { return 0 }
        if r.lowerBound == grep.startIndex { return 46 }
        let before = grep[grep.index(before: r.lowerBound)]
        return before.isLetter || before.isNumber ? 38 : 46
    }
    /// The words around a match inside, for the row to show — only when the name alone wouldn't have found it.
    static func snippet(_ query: String, _ item: SSSItem) -> String? {
        guard !item.text.isEmpty else { return nil }
        let names = words(item.title) + words(item.app) + words(item.host)
        for t in fold(query).split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init) where t.count >= 3 && fit(t, names) == 0 {
            guard let r = item.text.range(of: t, options: [.caseInsensitive, .diacriticInsensitive]) else { continue }
            let from = item.text.index(r.lowerBound, offsetBy: -18, limitedBy: item.text.startIndex) ?? item.text.startIndex
            let to = item.text.index(r.upperBound, offsetBy: 26, limitedBy: item.text.endIndex) ?? item.text.endIndex
            let cut = item.text[from..<to].split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
            return (from > item.text.startIndex ? "…" : "") + cut + (to < item.text.endIndex ? "…" : "")
        }
        return nil
    }
    /// What an address says about where in the site it is: "/AdvancedDNS/1143680759" → "Advanced DNS",
    /// "/Account/Login" → "Account › Login". Numbers and ids are left out.
    static func pathLabel(_ url: String) -> String {
        guard let c = URLComponents(string: url) else { return "" }
        let parts = c.path.split(separator: "/").map(String.init).filter { p in
            !p.isEmpty && p.count <= 28 && !p.allSatisfy { $0.isNumber } && !(p.count >= 12 && p.allSatisfy { $0.isHexDigit || $0 == "-" })
        }.suffix(2).map { p -> String in
            var w = (p as NSString).deletingPathExtension.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
            w = w.replacingOccurrences(of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression)
            w = w.replacingOccurrences(of: "([A-Z]+)([A-Z][a-z])", with: "$1 $2", options: .regularExpression)
            return w.prefix(1).uppercased() + w.dropFirst()
        }
        return parts.joined(separator: " › ")
    }
    /// Things in the list that share a name, told apart: by each page's own heading if they differ, else by where in
    /// the site each is, else by its place among the tabs. Returns what to add after the name, by item id.
    static func tellApart(_ items: [SSSItem]) -> [String: String] {
        var out: [String: String] = [:]
        let groups = Dictionary(grouping: items.filter { $0.kind != .app }, by: { fold($0.title) + "|" + $0.bundle })
        for group in groups.values where group.count > 1 {
            func distinct(_ v: [String]) -> Bool { Set(v).count == v.count && !v.contains("") }
            let heads = group.map { h -> String in
                let line = h.heading.split(whereSeparator: \.isNewline).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
                return fold(line) == fold(h.title) ? "" : String(line.prefix(48))
            }
            let paths = group.map { pathLabel($0.url) }
            let both = zip(heads, paths).map { h, p in h.isEmpty ? p : p.isEmpty || fold(h).contains(fold(p)) ? h : h + " · " + p }
            let chosen = distinct(heads) ? heads : distinct(paths) ? paths : distinct(both) ? both
                : group.map { $0.kind == .tab ? (both[group.firstIndex(of: $0) ?? 0].isEmpty ? "" : both[group.firstIndex(of: $0) ?? 0] + " · ") + "tab \($0.tab)" : "" }
            for (i, item) in group.enumerated() where !chosen[i].isEmpty { out[item.id] = chosen[i] }
        }
        return out
    }
    /// The whole query against one item: every typed word must fit somewhere (its name, its app, its address, or inside it).
    static func score(_ query: String, _ item: SSSItem) -> Double? {
        let tokens = fold(query).split { !($0.isLetter || $0.isNumber) }.map(String.init)
        guard !tokens.isEmpty else { return 0 }
        let title = words(item.title), app = words(item.app), host = words(item.host), named = words(item.windowSummary), wname = words(item.windowName)
        let rest = words(item.url.replacingOccurrences(of: item.host, with: " "))
        var total = 0.0
        for t in tokens {
            let s = max(fit(t, title), fit(t, named) * 0.92, fit(t, wname) * 0.55, fit(t, app) * 0.9, fit(t, host) * 0.85, fit(t, rest) * 0.5, inside(t, item.grep))
            if s == 0 { return nil }
            total += s
        }
        var out = total / Double(tokens.count)
        let q = fold(query).trimmingCharacters(in: .whitespaces)
        let name = fold(item.title)
        if q.count >= 3, name.contains(q) { out += 12 }                         // typed as it's written
        if q.count >= 3, fold(item.windowSummary).contains(q) { out += 8 }      // the window's own name, as typed
        out += about(tokens, q, item)
        out += max(0, 8 - Double(item.order) * 0.4)                             // what you used last, first
        // The thing's whole name, typed: that thing, before anything that only mentions it ("paradox" is the app
        // PARADOX, not a tab about it: his report, 2026-11-19). An app whose name starts that way isn't held back either.
        if q.count >= 2, name == q || fold(item.app) == q && item.kind != .tab { out += 24 }
        else if item.kind == .app, !(q.count >= 3 && name.hasPrefix(q)) { out -= 4 }
        return out
    }
    /// How much a thing is about the words, from what it says inside (his ask, 2026-11-20: of three things that all
    /// say PARADOX, "find the most relevant one"). How often each word comes up (fewer counts for less on a long page),
    /// the page's own heading saying it, and the words together as typed. Up to 20 — a tie-breaker between things that
    /// all match, never enough to lift something that only mentions a word once over the thing named by it.
    static func about(_ tokens: [String], _ q: String, _ item: SSSItem) -> Double {
        guard !item.grep.isEmpty else { return 0 }
        let g = item.grep, size = max(1.0, Double(g.count) / 6)               // about how many words
        var per = 0.0
        for t in tokens where t.count >= 3 {
            var n = 0, from = g.startIndex
            while n < 60, let r = g.range(of: t, range: from..<g.endIndex) { n += 1; from = r.upperBound }
            guard n > 0 else { continue }
            let density = Double(n) / size * 1000                              // times in a thousand words
            per += min(9, 2.2 * log2(1 + Double(n)) + min(3, density / 4))
        }
        var out = per / Double(max(1, tokens.filter { $0.count >= 3 }.count))
        let head = fold(item.heading)
        if q.count >= 3, !head.isEmpty, tokens.allSatisfy({ head.contains($0) }) { out += 6 }
        if tokens.count > 1, q.count >= 5, g.contains(q) { out += 5 }
        return min(20, out)
    }
    /// A name for a window, to see at a glance what's in it (his format, 2026-11-27): "Summary | Tab | Tab | Tab |
    /// Tab". The summary is short and useful: the words most of its tabs share, else the sites they're on. Then each
    /// tab by its short name, five at most, and "+N" for the rest.
    static let quiet: Set<String> = ["the", "and", "for", "with", "you", "your", "new", "tab", "home", "page", "google", "search", "www", "com",
                                     "http", "https", "untitled", "dashboard", "inbox", "login", "log", "sign", "account", "settings", "from", "this", "that"]
    static func shortName(_ title: String) -> String {
        var s = title
        for cut in [" · ", " | ", " - ", " – ", " — ", ": "] { if let r = s.range(of: cut), s.distance(from: s.startIndex, to: r.lowerBound) >= 3 { s = String(s[..<r.lowerBound]) } }
        s = s.trimmingCharacters(in: .whitespaces)
        return s.count > 22 ? String(s.prefix(21)).trimmingCharacters(in: .whitespaces) + "…" : s
    }
    static func suggestName(_ tabs: [SSSItem]) -> String {
        let ts = tabs.sorted { $0.tab < $1.tab }
        guard !ts.isEmpty else { return "" }
        var count: [String: Int] = [:], shown: [String: String] = [:], first: [String: Int] = [:]
        for (i, tab) in ts.enumerated() {
            var seen = Set<String>()
            for w in tab.title.split(whereSeparator: { !($0.isLetter || $0.isNumber) }) where w.count >= 3 {
                let k = fold(String(w))
                guard !quiet.contains(k), !k.allSatisfy(\.isNumber), seen.insert(k).inserted else { continue }
                count[k, default: 0] += 1; if shown[k] == nil { shown[k] = String(w); first[k] = i }
            }
        }
        let need = max(2, (ts.count + 1) / 2)
        let shared = count.filter { $0.value >= need }.sorted { $0.value != $1.value ? $0.value > $1.value : first[$0.key]! < first[$1.key]! }.prefix(2)
            .sorted { first[$0.key]! < first[$1.key]! }.map { shown[$0.key]! }
        var summary = shared.joined(separator: " ")
        if summary.isEmpty {                                                   // nothing shared: the sites it's on
            var sites: [String] = []
            for tab in ts {
                let parts = tab.host.split(separator: ".").map(String.init)
                guard parts.count >= 2 else { continue }
                let brand = parts.count >= 3 && ["co", "com", "org", "ac", "gov"].contains(parts[parts.count - 2]) ? parts[parts.count - 3] : parts[parts.count - 2]
                let b = brand.prefix(1).uppercased() + brand.dropFirst()
                if !sites.contains(b) { sites.append(b) }
            }
            summary = sites.count <= 2 ? sites.joined(separator: " & ") : sites.prefix(2).joined(separator: ", ") + " & more"
        }
        if summary.isEmpty { summary = ts[0].app }
        var names: [String] = []
        for tab in ts {
            var n = shortName(tab.title)
            if !shared.isEmpty {                                               // the summary's words aren't said again: "PARADOX Designer" → "Designer"
                let rest = n.split(separator: " ").filter { w in !shared.contains { fold($0) == fold(String(w)) } }.joined(separator: " ")
                if rest.contains(where: \.isLetter) { n = rest }
            }
            if fold(n) == fold(summary) || n.isEmpty { n = shortName(pathLabel(tab.url).isEmpty ? tab.host : pathLabel(tab.url)) }
            if !n.isEmpty, !names.contains(n) { names.append(n) }
        }
        let most = 5, extra = names.count - most
        return ([summary] + names.prefix(most) + (extra > 0 ? ["+\(extra)"] : [])).joined(separator: " | ")
    }
    static func search(_ query: String, in items: [SSSItem]) -> [SSSItem] {
        if query.trimmingCharacters(in: .whitespaces).isEmpty { return items.sorted { $0.order < $1.order } }
        return items.compactMap { i in score(query, i).map { (i, $0) } }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.order < $1.0.order }.map(\.0)
    }
    /// The parts of a name the query touched, to show brighter.
    static func marks(_ query: String, in title: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = []
        for t in query.split(whereSeparator: { !($0.isLetter || $0.isNumber) }) {
            if let r = title.range(of: String(t), options: [.caseInsensitive, .diacriticInsensitive]) { out.append(r) }
        }
        return out.sorted { $0.lowerBound < $1.lowerBound }
    }
}

// MARK: reading the Mac

@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ el: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError
@_silgen_name("_AXUIElementCreateWithRemoteToken")
private func _AXUIElementCreateWithRemoteToken(_ data: CFData) -> Unmanaged<AXUIElement>?

final class SSSIndex {
    static let shared = SSSIndex()
    /// Renders and tests search this instead of the real Mac.
    static var fixture: [SSSItem]?
    private(set) var items: [SSSItem] = []
    private var elements: [String: AXUIElement] = [:]           // a window item's id → the window itself
    private let work = DispatchQueue(label: "focus.sss", qos: .userInitiated)
    private var busy = false, again: [() -> Void] = []
    /// Browsers that are open but haven't been allowed yet (or were refused): their tabs can't be read.
    private(set) var tabsWaiting: [String] = []

    static let chromium = ["com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary", "com.brave.Browser",
                           "com.microsoft.edgemac", "com.vivaldi.Vivaldi", "org.chromium.Chromium"]
    static let safari = ["com.apple.Safari", "com.apple.SafariTechnologyPreview"]
    static var windowsAllowed: Bool {
        let ok = AXIsProcessTrusted()
        if !ok && !axReported { axReported = true; ferr(.accessibilityMissing, "SSS can't read or raise windows: Focus has no Accessibility permission") }
        return ok
    }
    private static var axReported = false
    /// The one deliberate ask for Accessibility: macOS shows its own prompt, with a button to System Settings.
    static func askWindows() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
    /// Whether Focus may script this browser: 0 yes, -1744 not asked yet, -1743 refused. `ask` shows macOS's prompt.
    static func automation(_ bundle: String, ask: Bool) -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundle)
        return AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, ask)
    }
    /// Asks for each open browser in turn, then re-reads.
    func askTabs(_ done: @escaping () -> Void) {
        let waiting = tabsWaiting
        DispatchQueue.global(qos: .userInitiated).async {
            for b in waiting { _ = SSSIndex.automation(b, ask: true) }
            DispatchQueue.main.async { self.refresh(done) }
        }
    }

    static var lastScriptError = ""
    /// Runs a script with a time limit, off the main thread. Returns what it printed, or nil.
    static func script(_ source: String, limit: TimeInterval = 3) -> String? { run(source, limit: limit, quiet: false).out }
    static func run(_ source: String, limit: TimeInterval, quiet: Bool) -> (out: String?, err: String) {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-e", source]
        let out = Pipe(), err = Pipe(); p.standardOutput = out; p.standardError = err
        guard (try? p.run()) != nil else { if !quiet { ferr(.scriptCouldNotStart, "osascript would not start") }; return (nil, "could not start") }
        DispatchQueue.global().asyncAfter(deadline: .now() + limit) { if p.isRunning { p.terminate() } }
        let data = out.fileHandleForReading.readDataToEndOfFile(), problem = err.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        var said = ""
        if p.terminationStatus != 0 {                                           // said in Focus.log, so a failure is never silent
            said = String(data: problem, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if said.isEmpty { said = "stopped after \(limit) s" }
            if !quiet { lastScriptError = said; ferr(ErrorLog.scriptCode(said), "SSS: a script failed", ["said": said.prefix(200), "status": p.terminationStatus]) }
        }
        return (p.terminationStatus == 0 ? String(data: data, encoding: .utf8) : nil, said)
    }
    static func tabScript(_ bundle: String) -> String {
        let chrome = !safari.contains(bundle)
        return """
        tell application id "\(bundle)"
        set o to ""
        set us to ASCII character 31
        set rs to ASCII character 30
        set k to 0
        repeat with w in windows
        set k to k + 1
        try
        set wid to id of w
        set a to \(chrome ? "active tab index of w" : "index of current tab of w")
        set m to "normal"
        set g to ""
        \(chrome ? "try\nset m to (mode of w) as text\nend try\ntry\nset g to (given name of w) as text\nend try" : "")
        set ts to \(chrome ? "title" : "name") of tabs of w
        set ls to URL of tabs of w
        repeat with i from 1 to count of ts
        set u to ""
        try
        set u to (item i of ls) as text
        end try
        set o to o & wid & us & k & us & i & us & (i = a) & us & (item i of ts) & us & u & us & m & us & g & rs
        end repeat
        end try
        end repeat
        return o
        end tell
        """
    }
    /// One browser's answer → its tabs. Each record: window id, window place, tab place, is-current, name, address.
    static func parseTabs(_ text: String, app: String, bundle: String, pid: pid_t, path: String, front: Int) -> [SSSItem] {
        text.split(separator: "\u{1E}").compactMap { rec in
            let p = rec.split(separator: "\u{1F}", omittingEmptySubsequences: false).map(String.init)
            guard p.count >= 6, let wid = Int(p[0]), let k = Int(p[1]), let i = Int(p[2]) else { return nil }
            let current = p[3].trimmingCharacters(in: .whitespacesAndNewlines) == "true"
            let title = p[4].trimmingCharacters(in: .whitespacesAndNewlines)
            return SSSItem(id: "t:\(bundle):\(wid):\(i)", kind: .tab, title: title.isEmpty ? p[5] : title, app: app, bundle: bundle, pid: pid, path: path,
                           url: p[5].trimmingCharacters(in: .whitespacesAndNewlines), window: wid, tab: i,
                           order: current ? front + (k - 1) : front + 20 + (k - 1) * 3,   // a window's current tab ranks as the window does
                           secret: p.count > 6 && p[6].contains("incognito"), windowName: p.count > 7 ? p[7].trimmingCharacters(in: .whitespacesAndNewlines) : "")
        }
    }

    /// A window's name without its app's name on the end ("Inbox - Google Chrome" → "Inbox"): the row already says the app.
    static func plainTitle(_ title: String, app: String) -> String {
        for dash in [" - ", " – ", " — "] where title.hasSuffix(dash + app) && title.count > (dash + app).count { return String(title.dropLast((dash + app).count)) }
        return title.isEmpty ? app : title
    }
    private struct AppInfo { let pid: pid_t, bundle: String, name: String, path: String }
    private static func string(_ el: AXUIElement, _ attr: String) -> String {
        var v: CFTypeRef?; return AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success ? (v as? String ?? "") : ""
    }
    private static func frame(_ el: AXUIElement) -> CGRect? {
        var p: CFTypeRef?, s: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &p) == .success,
              AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &s) == .success,
              let pv = p, let sv = s, CFGetTypeID(pv) == AXValueGetTypeID(), CFGetTypeID(sv) == AXValueGetTypeID() else { return nil }
        var pt = CGPoint.zero, sz = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &pt); AXValueGetValue(sv as! AXValue, .cgSize, &sz)
        return CGRect(origin: pt, size: sz)
    }
    /// An app's windows. The ordinary list leaves out windows on other desktops (Spaces), so when the window server
    /// shows more than Accessibility returned, the rest are found by asking for each element in turn (0.12 s at most).
    private static func windows(of pid: pid_t, expecting: Int) -> [AXUIElement] {
        let appEl = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(appEl, 0.3)
        var v: CFTypeRef?
        var found = AXUIElementCopyAttributeValue(appEl, kAXWindowsAttribute as CFString, &v) == .success ? (v as? [AXUIElement] ?? []) : []
        guard found.count < expecting else { return found }
        var token = Data(count: 20)
        token.replaceSubrange(0..<4, with: withUnsafeBytes(of: pid) { Data($0) })
        token.replaceSubrange(4..<8, with: withUnsafeBytes(of: Int32(0)) { Data($0) })
        token.replaceSubrange(8..<12, with: withUnsafeBytes(of: Int32(0x636f_636f)) { Data($0) })
        let began = Date()
        for n in 0..<1000 where Date().timeIntervalSince(began) < 0.12 {
            token.replaceSubrange(12..<20, with: withUnsafeBytes(of: UInt64(n)) { Data($0) })
            guard let el = _AXUIElementCreateWithRemoteToken(token as CFData)?.takeRetainedValue() else { continue }
            AXUIElementSetMessagingTimeout(el, 0.1)
            let sub = string(el, kAXSubroleAttribute)
            if sub == "AXStandardWindow" || sub == "AXDialog", !found.contains(where: { CFEqual($0, el) }) { found.append(el) }
        }
        return found
    }

    /// Re-reads everything, off the main thread, then calls back on it.
    func refresh(_ done: @escaping () -> Void = {}) {
        if SSSIndex.fixture != nil { items = SSSIndex.fixture!; done(); return }
        if busy { again.append(done); return }
        busy = true
        let me = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated && $0.processIdentifier != me }
            .compactMap { a -> AppInfo? in
                guard let url = a.bundleURL else { return nil }
                return AppInfo(pid: a.processIdentifier, bundle: a.bundleIdentifier ?? url.lastPathComponent, name: a.localizedName ?? url.deletingPathExtension().lastPathComponent, path: url.path)
            }
        let trusted = SSSIndex.windowsAllowed
        work.async {
            // Front to back, every desktop: who owns each ordinary window, and where it is.
            let cg = (CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
            let onScreen = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
            func plain(_ list: [[String: Any]]) -> [(pid: pid_t, rect: CGRect, titled: Bool)] {
                list.compactMap { w in
                    guard (w[kCGWindowLayer as String] as? Int) == 0, let pid = w[kCGWindowOwnerPID as String] as? pid_t,
                          let b = w[kCGWindowBounds as String] as? [String: CGFloat], (b["Width"] ?? 0) > 60, (b["Height"] ?? 0) > 60 else { return nil }
                    return (pid, CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0), !((w[kCGWindowName as String] as? String) ?? "").isEmpty)
                }
            }
            let stack = plain(onScreen), all = plain(cg)
            func place(_ pid: pid_t, _ r: CGRect?) -> Int? {
                guard let r else { return nil }
                return stack.firstIndex { $0.pid == pid && abs($0.rect.minX - r.minX) < 2 && abs($0.rect.minY - r.minY) < 2 && abs($0.rect.width - r.width) < 2 }
            }
            var out: [SSSItem] = [], els: [String: AXUIElement] = [:], waiting: [String] = []
            let lock = NSLock(), group = DispatchGroup()
            for (rank, app) in apps.enumerated() {
                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    defer { group.leave() }
                    let front = stack.firstIndex { $0.pid == app.pid } ?? (300 + rank)
                    var mine: [SSSItem] = [], myEls: [String: AXUIElement] = [:]
                    // Tabs, from the browser itself.
                    var tabs: [SSSItem] = []
                    if SSSIndex.chromium.contains(app.bundle) || SSSIndex.safari.contains(app.bundle) {
                        if SSSIndex.automation(app.bundle, ask: false) == noErr, let text = SSSIndex.script(SSSIndex.tabScript(app.bundle)) {
                            tabs = SSSIndex.parseTabs(text, app: app.name, bundle: app.bundle, pid: app.pid, path: app.path, front: front)
                        } else { lock.lock(); waiting.append(app.bundle); lock.unlock() }
                    }
                    let current = tabs.filter { $0.order < front + 20 }.map(\.title).filter { !$0.isEmpty }
                    // Windows, from Accessibility.
                    if trusted {
                        let expecting = max(all.filter { $0.pid == app.pid && $0.titled }.count, all.filter { $0.pid == app.pid }.isEmpty ? 0 : 1)
                        for (n, w) in SSSIndex.windows(of: app.pid, expecting: expecting).enumerated() {
                            let sub = SSSIndex.string(w, kAXSubroleAttribute), title = SSSIndex.string(w, kAXTitleAttribute)
                            guard sub == "AXStandardWindow" || (sub == "AXDialog" && !title.isEmpty) else { continue }
                            if current.contains(where: { title.hasPrefix($0) }) || (!tabs.isEmpty && tabs.contains { !$0.windowName.isEmpty && title.hasPrefix($0.windowName) }) { continue }        // a browser window already listed as its current tab (or by the name it was given)
                            let id = "w:\(app.pid):\(n):\(title)"
                            var cg: CGWindowID = 0; _ = _AXUIElementGetWindow(w, &cg)
                            mine.append(SSSItem(id: id, kind: .window, title: SSSIndex.plainTitle(title, app: app.name), app: app.name, bundle: app.bundle, pid: app.pid, path: app.path,
                                                window: Int(cg), order: place(app.pid, SSSIndex.frame(w)) ?? (front + 40 + n)))
                            myEls[id] = w
                        }
                    }
                    if mine.isEmpty && tabs.isEmpty {                            // no window to name: the app itself
                        mine.append(SSSItem(id: "a:\(app.pid)", kind: .app, title: app.name, app: app.name, bundle: app.bundle, pid: app.pid, path: app.path, order: front))
                    }
                    lock.lock(); out += mine + tabs; els.merge(myEls) { a, _ in a }; lock.unlock()
                }
            }
            group.wait()
            DispatchQueue.main.async {
                self.items = out.map { self.withName(self.withText($0)) }; self.elements = els; self.tabsWaiting = waiting.sorted(); self.busy = false
                done()
                if !self.again.isEmpty { let next = self.again; self.again = []; self.refresh { next.forEach { $0() } } }
            }
        }
    }

    // MARK: going there

    // MARK: what's inside — a page's text, a window's text. Read in the background, kept in memory only, never saved.

    private var inside: [String: (text: String, head: String, at: Date)] = [:]      // by address (tabs) or app + name (windows)
    private var missed: [String: Date] = [:]                           // a page that wouldn't answer: not asked again for a while
    private var deepening = false
    /// Browsers whose "Allow JavaScript from Apple Events" is off: their pages can be found by name, not by contents.
    private(set) var scriptOff: [String] = []
    /// The last read, counted: for --sss-go and --diagnose.
    private(set) var lastRead = ""
    /// Apps built on Chromium (Electron, CEF) and the browsers themselves: asking them for their text through
    /// Accessibility switches on a slower mode inside them, so Focus doesn't.
    private static var heavy: [String: Bool] = [:]
    static func readable(_ item: SSSItem) -> Bool {
        if chromium.contains(item.bundle) || safari.contains(item.bundle) || ["org.mozilla.firefox", "company.thebrowser.Browser"].contains(item.bundle) { return false }
        if let h = heavy[item.path] { return !h }
        let fw = item.path + "/Contents/Frameworks/"
        let h = FileManager.default.fileExists(atPath: fw + "Electron Framework.framework") || FileManager.default.fileExists(atPath: fw + "Chromium Embedded Framework.framework")
        heavy[item.path] = h; return !h
    }
    /// Reads what's open in the background, every few minutes, so that by the time the bar opens the pages have
    /// already been read — a tab Chrome has put to sleep can't be read, and isn't woken, so it has to be caught while
    /// it's awake. Only while Super Smart Search is unlocked; kept in memory only.
    func keepWarm() {
        guard SSSIndex.fixture == nil, warmer == nil else { return }
        let go = { [weak self] in
            guard let self, !DesktopModel.gated, !SSSController.shared.shown else { return }
            self.refresh { self.deepen(patient: true) {} }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: go)
        let t = Timer(timeInterval: 150, repeats: true) { _ in go() }; t.tolerance = 30
        RunLoop.main.add(t, forMode: .common); warmer = t
    }
    private var warmer: Timer?
    /// Names given in the bar to windows that can't hold one themselves (Safari's, other apps'): kept while Focus runs.
    private var nicknames: [String: String] = [:]
    private static func nickKey(_ i: SSSItem) -> String { i.kind == .tab ? "b:\(i.bundle):\(i.window)" : "w:\(i.pid):\(i.window)" }
    private func withName(_ i: SSSItem) -> SSSItem {
        guard i.windowName.isEmpty, let n = nicknames[SSSIndex.nickKey(i)] else { return i }
        var o = i; o.windowName = n; return o
    }
    /// Can this thing's window be named? A tab's window, or a window Focus could tell apart from the others.
    static func nameable(_ i: SSSItem) -> Bool { (i.kind == .tab && i.window != 0) || (i.kind == .window && i.window != 0) }
    /// Names the window this thing is in (an empty name takes the name away). Chrome and its family keep it themselves
    /// (Window ▸ Name Window…, so it shows in Chrome too and lasts); anything else, Focus remembers it.
    func name(_ i: SSSItem, _ text: String, _ done: @escaping () -> Void = {}) {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SSSIndex.nameable(i) else { done(); return }
        if i.kind == .tab, SSSIndex.chromium.contains(i.bundle) {
            let q = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            work.async {
                _ = SSSIndex.script("tell application id \"\(i.bundle)\" to set given name of (first window whose id is \(i.window)) to \"\(q)\"")
                DispatchQueue.main.async { self.refresh(done) }
            }
        } else {
            nicknames[SSSIndex.nickKey(i)] = name.isEmpty ? nil : name
            items = items.map { $0.kind == i.kind && SSSIndex.nickKey($0) == SSSIndex.nickKey(i) ? { var o = $0; o.windowName = name; return o }($0) : $0 }
            done()
        }
    }
    /// The tabs in the window this thing is in, for a suggested name.
    func windowTabs(_ i: SSSItem) -> [SSSItem] {
        i.kind == .tab ? items.filter { $0.kind == .tab && $0.bundle == i.bundle && $0.window == i.window } : [i]
    }
    private static func key(_ i: SSSItem) -> String { i.kind == .tab ? "t|" + i.url : "w|\(i.pid)|\(i.title)" }
    private func withText(_ i: SSSItem) -> SSSItem {
        guard let t = inside[SSSIndex.key(i)], !i.secret else { return i }
        var o = i; o.text = t.text; o.grep = SSSRank.fold(t.text); o.heading = t.head; return o
    }
    /// The words in a window: what its text fields and labels say. Never a password field, never a web view.
    static func windowText(_ root: AXUIElement) -> String {
        var out = "", nodes = 0
        let deadline = Date().addingTimeInterval(0.25), names = [kAXRoleAttribute, kAXValueAttribute, kAXTitleAttribute, kAXChildrenAttribute, kAXSubroleAttribute] as CFArray
        func walk(_ el: AXUIElement, _ depth: Int) {
            guard depth < 16, nodes < 900, out.count < 20000, Date() < deadline else { return }
            nodes += 1
            var vals: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(el, names, [], &vals) == .success, let a = vals as? [Any], a.count == 5 else { return }
            let role = a[0] as? String ?? "", sub = a[4] as? String ?? ""
            if role == "AXWebArea" || role == "AXMenuBar" || sub == "AXSecureTextField" { return }
            if let v = a[1] as? String, !v.isEmpty { out += (v.count > 20000 ? String(v.suffix(20000)) : v) + "\n" }
            else if let t = a[2] as? String, !t.isEmpty, role != "AXWindow" { out += t + "\n" }
            for c in (a[3] as? [AXUIElement]) ?? [] { walk(c, depth + 1) }
        }
        walk(root, 0)
        return String(out.suffix(20000))
    }
    static func pageScript(_ item: SSSItem) -> String {
        let js = "location.href+String.fromCharCode(31)+((document.querySelector('h1')||{}).innerText||'').slice(0,120)+String.fromCharCode(31)+((document.body&&document.body.innerText)||'').slice(0,20000)"
        let ask = safari.contains(item.bundle) ? "do JavaScript \"\(js)\" in tab \(item.tab) of window id \(item.window)"
                                               : "execute tab \(item.tab) of window id \(item.window) javascript \"\(js)\""
        return "with timeout of 2 seconds\ntell application id \"\(item.bundle)\"\nreturn (\(ask)) as text\nend tell\nend timeout"
    }
    /// Whether the browser lets a script read a page. Its own error says when the setting is off.
    static func pagesAllowed(_ bundle: String) -> Bool {
        let ask = safari.contains(bundle) ? "do JavaScript \"1\" in current tab of front window" : "execute active tab of front window javascript \"1\""
        let r = run("with timeout of 3 seconds\ntell application id \"\(bundle)\" to \(ask)\nend timeout", limit: 4, quiet: true)
        return !(r.out == nil && r.err.contains("JavaScript"))
    }
    /// Reads what's inside the things already listed: windows first (quick), then pages, the most recent first, four
    /// at a time, for at most eight seconds. What it couldn't reach this time it reaches next time.
    func deepen(patient: Bool = false, _ done: @escaping () -> Void) {
        guard SSSIndex.fixture == nil, !deepening else { return }
        deepening = true
        let now = Date(), items = self.items, els = self.elements
        let open = Set(items.map(SSSIndex.key))                                 // what was read stays while it's still open
        inside = inside.filter { open.contains($0.key) || now.timeIntervalSince($0.value.at) < 600 }; missed = missed.filter { now.timeIntervalSince($0.value) < 600 }
        func stale(_ i: SSSItem, _ age: TimeInterval) -> Bool { inside[SSSIndex.key(i)].map { now.timeIntervalSince($0.at) > age } ?? true }
        let wins = items.filter { $0.kind == .window && els[$0.id] != nil && stale($0, 15) && SSSIndex.readable($0) }
        var seen = Set<String>()
        let tabs = items.filter { $0.kind == .tab && !$0.secret && $0.url.hasPrefix("http") && stale($0, 120) && missed[SSSIndex.key($0)] == nil && seen.insert($0.url).inserted }
            .sorted { $0.order < $1.order }
        DispatchQueue.global(qos: .utility).async {
            var got: [String: String] = [:], lost: [String] = [], off: [String] = []
            var late = 0, wrong = 0, failed = 0, slow = 0.0
            let lock = NSLock()
            for w in wins { if let el = els[w.id] { let t = SSSIndex.windowText(el); got[SSSIndex.key(w)] = "\u{1F}" + t } }
            var allowed = Set<String>()
            for b in Set(tabs.map(\.bundle)) { if SSSIndex.pagesAllowed(b) { allowed.insert(b) } else { off.append(b) } }
            let q = OperationQueue(); q.maxConcurrentOperationCount = patient ? 3 : 4
            let deadline = Date().addingTimeInterval(patient ? 240 : 8)            // in the background, every page it can; with the bar open, what it can in a moment
            for t in tabs where allowed.contains(t.bundle) {
                q.addOperation {
                    guard Date() < deadline else { lock.lock(); late += 1; lock.unlock(); return }
                    let began = Date()
                    let r = SSSIndex.run(SSSIndex.pageScript(t), limit: 4, quiet: true)
                    let parts = (r.out ?? "").split(separator: "\u{1F}", maxSplits: 2, omittingEmptySubsequences: false)
                    lock.lock(); defer { lock.unlock() }
                    slow = max(slow, Date().timeIntervalSince(began))
                    if parts.count == 3, parts[0].trimmingCharacters(in: .whitespacesAndNewlines) == t.url { got[SSSIndex.key(t)] = String(parts[1]) + "\u{1F}" + String(parts[2]) }   // the page at that place is still that page
                    else { lost.append(SSSIndex.key(t)); if parts.count == 3 { wrong += 1 } else { failed += 1; if failed <= 3 { NSLog("SSS read failed: %@ — %@", t.url, r.err) } } }
                }
            }
            q.waitUntilAllOperationsAreFinished()
            DispatchQueue.main.async {
                let at = Date()
                for (k, v) in got {                                       // heading, then text
                    let p = v.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)
                    self.inside[k] = (p.count == 2 ? String(p[1]) : v, p.count == 2 ? String(p[0]).trimmingCharacters(in: .whitespacesAndNewlines) : "", at)
                }
                for k in lost { self.missed[k] = at }
                self.lastRead = "pages: \(tabs.count) asked, \(got.count - wins.count) read, \(late) not reached in time, \(wrong) moved, \(failed) wouldn't answer; slowest \(String(format: "%.1f", slow)) s"
                self.scriptOff = off.sorted(); self.items = self.items.map(self.withText); self.deepening = false
                done()
            }
        }
    }

    private static func raise(_ w: AXUIElement) {
        AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementPerformAction(w, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(w, kAXMainAttribute as CFString, kCFBooleanTrue)
    }
    private static func bringForward(_ pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        if app.isHidden { app.unhide() }
        if #available(macOS 14.0, *) { NSApp.yieldActivation(to: app) }
        let ok = app.activate(options: [])
        // macOS can accept and still not do it: look, and if it isn't in front, open it the way the Dock does.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier != pid, let url = app.bundleURL else { return }
            ferr(.notBroughtForward, "SSS: \(app.localizedName ?? "?") did not come forward — opening it instead", ["id": app.bundleIdentifier ?? "?", "activate": ok ? "accepted" : "refused", "front": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"])
            let c = NSWorkspace.OpenConfiguration(); c.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: c)
        }
    }
    /// Chooses the tab in its browser and has the browser come forward itself. The tab is found by its address at the
    /// moment of going (tabs move and close after the list was read); its remembered place is only the fallback.
    static func openScript(_ item: SSSItem) -> String {
        let safari = SSSIndex.safari.contains(item.bundle)
        let url = item.url.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let choose = safari ? "set current tab of w to tab i of w" : "set active tab index of w to i"
        return """
        tell application id "\(item.bundle)"
        set target to "\(url)"
        set found to false
        try
        set w to window id \(item.window)
        if (URL of tab \(item.tab) of w) is target then
        set i to \(item.tab)
        \(choose)
        set index of w to 1
        set found to true
        end if
        end try
        if not found then
        repeat with w in windows
        try
        set ls to URL of tabs of w
        repeat with i from 1 to count of ls
        if (item i of ls) is target then
        \(choose)
        set index of w to 1
        set found to true
        exit repeat
        end if
        end repeat
        end try
        if found then exit repeat
        end repeat
        end if
        activate
        return found
        end tell
        """
    }
    /// Brings the item forward: the tab is chosen in its browser, the window raised, the app made active.
    func open(_ item: SSSItem) {
        guard SSSIndex.fixture == nil else { return }
        switch item.kind {
        case .tab:
            let source = SSSIndex.openScript(item)
            let trusted = SSSIndex.windowsAllowed
            work.async {
                let found = SSSIndex.script(source, limit: 5)?.trimmingCharacters(in: .whitespacesAndNewlines)
                if found != "true" { ferr(.tabNotFound, "SSS: the tab was not found", ["answer": found ?? "the browser did not answer", "browser": item.bundle]) }
                if trusted {                                              // and the browser's window itself, over its other windows
                    let wins = SSSIndex.windows(of: item.pid, expecting: 0)
                    if let w = wins.first(where: { !item.title.isEmpty && SSSIndex.string($0, kAXTitleAttribute).hasPrefix(item.title) }) { SSSIndex.raise(w) }
                }
                DispatchQueue.main.async { SSSIndex.bringForward(item.pid) }
            }
        case .window:
            if let w = elements[item.id] { SSSIndex.raise(w) }
            SSSIndex.bringForward(item.pid)
        case .app:
            SSSIndex.bringForward(item.pid)
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: item.path), configuration: NSWorkspace.OpenConfiguration())   // an app with no window opens one
        case .place, .web:                                                // not open yet: macOS opens it (an app, a file, a settings pane, a search)
            if let u = URL(string: item.url) { NSWorkspace.shared.open(u) }
        }
    }
}

// MARK: things that aren't open — Open Anything (experimental, his call 2026-12-02: "Make this an exp. feature as I'm
// not sure yet"). Apps not running, files, System Settings, and the web when nothing else fits. Open things still win
// unless a closed thing is clearly the better match. Files come from macOS's own Spotlight index: no new permission.

enum SSSPlaces {
    /// The Experimental switch on Super Smart Search's page. Off by default.
    static var on: Bool {
        get { fixtureOn ?? UserDefaults.standard.bool(forKey: "sssOpenAnything") }
        set { UserDefaults.standard.set(newValue, forKey: "sssOpenAnything"); if newValue { warm() } }
    }
    static var fixtureOn: Bool?                                 // renders and tests turn it on without touching the setting
    static var fixture: [SSSItem]?                              // renders and tests: made-up closed things instead of the Mac's
    /// How much less a closed thing counts than an open one: something already open wins a near tie.
    static let behind = 20.0
    private static var appList: [SSSItem] = [], appsAt = Date.distantPast
    private static let work = DispatchQueue(label: "focus.sss.places", qos: .utility)

    static let settingsPath = "/System/Applications/System Settings.app"
    /// System Settings' panes, by the names people call them, and how macOS opens each one.
    static let panes: [(String, String)] = [
        ("Wi‑Fi", "com.apple.wifi-settings-extension"), ("Bluetooth", "com.apple.BluetoothSettings"),
        ("Network", "com.apple.Network-Settings.extension"), ("Sound", "com.apple.Sound-Settings.extension"),
        ("Displays", "com.apple.Displays-Settings.extension"), ("Battery", "com.apple.Battery-Settings.extension"),
        ("Notifications", "com.apple.Notifications-Settings.extension"), ("Appearance", "com.apple.Appearance-Settings.extension"),
        ("Wallpaper", "com.apple.Wallpaper-Settings.extension"), ("Keyboard", "com.apple.Keyboard-Settings.extension"),
        ("Trackpad", "com.apple.Trackpad-Settings.extension"), ("Mouse", "com.apple.Mouse-Settings.extension"),
        ("Privacy & Security", "com.apple.settings.PrivacySecurity.extension"), ("Accessibility", "com.apple.Accessibility-Settings.extension"),
        ("Software Update", "com.apple.Software-Update-Settings.extension"), ("Users & Groups", "com.apple.Users-Groups-Settings.extension"),
        ("Desktop & Dock", "com.apple.Desktop-Settings.extension"), ("Control Centre", "com.apple.ControlCenter-Settings.extension"),
        ("Lock Screen", "com.apple.Lock-Screen-Settings.extension"), ("Printers & Scanners", "com.apple.Print-Scanner-Settings.extension"),
        ("General", "com.apple.systempreferences.GeneralSettings"), ("Storage", "com.apple.settings.Storage"),
        ("Login Items", "com.apple.LoginItems-Settings.extension"), ("Date & Time", "com.apple.Date-Time-Settings.extension"),
        ("Screen Time", "com.apple.Screen-Time-Settings.extension"), ("Siri", "com.apple.Siri-Settings.extension"),
    ]
    static var settings: [SSSItem] {
        panes.map { SSSItem(id: "s:\($0.1)", kind: .place, title: $0.0, app: "System Settings", bundle: "com.apple.systempreferences", pid: 0,
                            path: settingsPath, url: "x-apple.systempreferences:\($0.1)", order: 60) }
    }
    /// Every app in the usual folders (one level, and Utilities), read in the background and kept ten minutes.
    static func warm() {
        guard fixture == nil, Date().timeIntervalSince(appsAt) > 600 else { return }
        appsAt = Date()
        work.async {
            let fm = FileManager.default, home = fm.homeDirectoryForCurrentUser.path
            var seen = Set<String>(), out: [SSSItem] = []
            for dir in ["/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities", home + "/Applications"] {
                for name in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] where name.hasSuffix(".app") {
                    let path = dir + "/" + name, title = String(name.dropLast(4))
                    guard seen.insert(title).inserted else { continue }
                    let id = Bundle(path: path)?.bundleIdentifier ?? ""
                    out.append(SSSItem(id: "p:" + path, kind: .place, title: title, app: dir.hasSuffix("Utilities") ? "Utilities" : "Applications",
                                       bundle: id, pid: 0, path: path, url: URL(fileURLWithPath: path).absoluteString, order: 50))
                }
            }
            DispatchQueue.main.async { appList = out }
        }
    }
    /// The closed things a search can choose from: apps that aren't running, the settings panes, and the files found
    /// for what's typed. Anything already open is left out (it's in the open list).
    static func candidates(open: [SSSItem], files: [SSSItem]) -> [SSSItem] {
        if let fixture { return fixture + files }
        let running = Set(open.filter { $0.kind == .app || $0.kind == .window || $0.kind == .tab }.map(\.bundle)).subtracting([""])
        let runningPaths = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.path })
        return appList.filter { !running.contains($0.bundle) && !runningPaths.contains($0.path) } + settings + files
    }
    /// The last resort, always there once something is typed: the words, searched for in the usual browser.
    static func web(_ query: String) -> SSSItem {
        let q = query.trimmingCharacters(in: .whitespaces)
        let browser = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        let name = browser.map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? "Browser"
        var c = URLComponents(string: "https://www.google.com/search")!; c.queryItems = [URLQueryItem(name: "q", value: q)]
        return SSSItem(id: "web", kind: .web, title: q, app: "Search the web · " + name, bundle: "", pid: 0,
                       path: browser?.path ?? "/Applications/Safari.app", url: c.url?.absoluteString ?? "", order: 999)
    }
    /// One answer, looking further: open things and closed ones ranked together (a closed one `behind`), the web last.
    static func search(_ query: String, open: [SSSItem], closed: [SSSItem], limit: Int) -> [SSSItem] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return Array(SSSRank.search(query, in: open).prefix(limit)) }
        var seen = Set<String>()
        let scored = open.compactMap { i in SSSRank.score(query, i).map { (i, $0) } }
            + closed.compactMap { i in SSSRank.score(query, i).map { (i, $0 - behind) } }
        let ranked = scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.order < $1.0.order }.map(\.0).filter { seen.insert($0.id).inserted }
        return Array(ranked.prefix(max(1, limit - 1))) + [web(query)]
    }
    /// The word in the bar before ↩: what Return will do.
    static func verb(_ item: SSSItem) -> String { item.kind == .place || item.kind == .web ? "Open" : "Found" }
}

/// Files for what's typed, from Spotlight's index (what Finder's search uses): no permission is asked for. The most
/// recently used come first. Asked again a moment after typing stops; an older answer that arrives late is ignored.
final class SSSFiles: NSObject {
    private var query: NSMetadataQuery?, wanted = "", asked = 0
    var found: [SSSItem] = []
    var onChange: () -> Void = {}
    func look(for text: String) {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q != wanted else { return }
        wanted = q; asked &+= 1; let mine = asked
        query?.stop(); query = nil
        if q.count < 2 || SSSPlaces.fixture != nil { if !found.isEmpty { found = []; onChange() }; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, self.asked == mine else { return }
            let words = q.split(separator: " ").map(String.init).filter { !$0.isEmpty }
            let m = NSMetadataQuery()
            m.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: words.map { NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, $0) }
                + [NSPredicate(format: "NOT %K ENDSWITH[c] '.app'", NSMetadataItemFSNameKey)])
            m.searchScopes = [NSMetadataQueryUserHomeScope]
            m.sortDescriptors = [NSSortDescriptor(key: "kMDItemLastUsedDate", ascending: false)]
            NotificationCenter.default.addObserver(self, selector: #selector(self.done(_:)), name: .NSMetadataQueryDidFinishGathering, object: m)
            self.query = m; m.start()
        }
    }
    @objc private func done(_ n: Notification) {
        guard let m = n.object as? NSMetadataQuery, m === query else { return }
        m.disableUpdates(); defer { m.stop() }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var out: [SSSItem] = []
        for i in 0..<min(m.resultCount, 400) {
            guard let r = m.result(at: i) as? NSMetadataItem, let path = r.value(forAttribute: NSMetadataItemPathKey) as? String,
                  !path.contains("/Library/") || path.contains("/Library/Mobile Documents/"), !path.contains("/."), !path.contains("/node_modules/") else { continue }
            let url = URL(fileURLWithPath: path), parent = url.deletingLastPathComponent().path
            var place = parent == home ? "Home" : (parent.hasPrefix(home) ? String(parent.dropFirst(home.count + 1)) : parent)
            if let r = place.range(of: "Library/Mobile Documents/com~apple~CloudDocs") { place = "iCloud Drive" + place[r.upperBound...] }
            guard let used = r.value(forAttribute: "kMDItemLastUsedDate") as? Date else { continue }   // files you have opened, not every file on disk
            out.append(SSSItem(id: "f:" + path, kind: .place, title: url.lastPathComponent, app: SSSFiles.where_(place, used), bundle: "", pid: 0,
                               path: path, url: url.absoluteString, order: 30 + out.count))
            if out.count == 20 { break }
        }
        found = out; onChange()
    }
    /// "Documents · opened yesterday": the folder it's in, and when it was last used if that was recently.
    static func where_(_ place: String, _ used: Date?) -> String {
        var p = place.components(separatedBy: "/").suffix(2).joined(separator: "/")
        if p.count > 34 { p = "…" + p.suffix(33) }
        guard let used else { return p }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: used), to: Calendar.current.startOfDay(for: Date())).day ?? 99
        return p + (days == 0 ? " · opened today" : days == 1 ? " · opened yesterday" : days < 7 ? " · opened \(days) days ago" : "")
    }
}

// MARK: the mark — "IQ", where the Q is the magnifying glass

enum SSSGlyph {
    /// The mark in a box (drawn for 30 × 22, y downwards): an I with its serifs, then a ring whose tail is a handle.
    static func path(in r: CGRect) -> CGPath {
        let p = CGMutablePath(), w = r.width, h = r.height
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        p.move(to: pt(0.14, 0.14)); p.addLine(to: pt(0.14, 0.80))
        p.move(to: pt(0.04, 0.14)); p.addLine(to: pt(0.24, 0.14))
        p.move(to: pt(0.04, 0.80)); p.addLine(to: pt(0.24, 0.80))
        let c = pt(0.60, 0.47), rad = 0.33 * h, k: CGFloat = 0.7071
        p.addEllipse(in: CGRect(x: c.x - rad, y: c.y - rad, width: rad * 2, height: rad * 2))
        p.move(to: CGPoint(x: c.x + rad * k * 0.7, y: c.y + rad * k * 0.7))
        p.addLine(to: CGPoint(x: c.x + rad * k + 0.22 * h, y: c.y + rad * k + 0.22 * h))   // the original (0.29), a little shorter: still plainly a handle. 0.13 was a stub and lost the glass ("you just changed the logo", 2026-11-18)
        return p
    }
    /// For the menu: a template image, so macOS colours it like the menu's other symbols.
    static func image(height: CGFloat = 13) -> NSImage {
        let size = NSSize(width: (height * 30 / 22).rounded(), height: height)
        let im = NSImage(size: size, flipped: true) { r in
            guard let g = NSGraphicsContext.current?.cgContext else { return false }
            g.addPath(path(in: r.insetBy(dx: 0.8, dy: 0.8))); g.setLineWidth(max(1.2, height * 0.11)); g.setLineCap(.round); g.setLineJoin(.round)
            g.setStrokeColor(NSColor.black.cgColor); g.strokePath(); return true
        }
        im.isTemplate = true; return im
    }
}
struct SSSGlyphShape: Shape { func path(in rect: CGRect) -> Path { Path(SSSGlyph.path(in: rect)) } }

/// The mark, in whatever colour the text around it is. `draws`: it writes itself when it appears.
struct SSSLogo: View {
    var height: CGFloat = 15
    var draws = false
    @State private var t: CGFloat = 1
    var body: some View {
        SSSGlyphShape().trim(from: 0, to: t)
            .stroke(style: StrokeStyle(lineWidth: max(1.2, height * 0.105), lineCap: .round, lineJoin: .round))
            .frame(width: height * 30 / 22, height: height)
            .onAppear {
                guard draws, !renderArgs.contains(where: { $0.hasPrefix("--render") || $0.hasPrefix("--selftest") }), !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
                t = 0; withAnimation(.easeOut(duration: 0.55)) { t = 1 }
            }
    }
}

/// The living mark, for the bar: the same IQ, but the lens is alive. Two movements (his design, 2026-11-18):
///   · always — the lens's rim turns slowly: it is listening;
///   · while searching — the lens fills with white from the bottom, higher the closer it is to one answer, full when
///     there is exactly one. Nothing found: it drains.
struct SSSLens: View {
    var level: Double                                           // 0 empty … 1 full
    var height: CGFloat = 24
    var ink: Color? = .white                                    // nil: the colour of the text around it (the sidebar)
    /// Moves only while someone is using it (the bar is up, a search is typed, the pointer is on it). A clock left
    /// running at rest re-laid out the whole Focus window 60 times a second: ~20% CPU doing nothing (2026-12-03).
    var alive = false
    static var still: Bool { renderArgs.contains(where: { $0.hasPrefix("--render") || $0.hasPrefix("--selftest") }) || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    struct Stem: Shape {                                        // the I and the handle: everything but the lens
        func path(in r: CGRect) -> Path {
            var p = Path(); let w = r.width, h = r.height
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
            p.move(to: pt(0.14, 0.14)); p.addLine(to: pt(0.14, 0.80))
            p.move(to: pt(0.04, 0.14)); p.addLine(to: pt(0.24, 0.14))
            p.move(to: pt(0.04, 0.80)); p.addLine(to: pt(0.24, 0.80))
            let c = pt(0.60, 0.47), rad = 0.33 * h, k: CGFloat = 0.7071
            p.move(to: CGPoint(x: c.x + rad * k, y: c.y + rad * k))
            p.addLine(to: CGPoint(x: c.x + rad * k + 0.22 * h, y: c.y + rad * k + 0.22 * h))
            return p
        }
    }
    struct Fluid: Shape {                                       // the white inside the lens, with a small moving wave on top
        var level: Double, phase: Double
        var animatableData: Double { get { level } set { level = newValue } }
        func path(in r: CGRect) -> Path {
            var p = Path()
            guard level > 0.001 else { return p }
            let top = r.maxY - r.height * CGFloat(min(level, 1)), amp = level >= 0.999 ? 0 : r.height * 0.045
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            for i in 0...16 {
                let x = r.minX + r.width * CGFloat(i) / 16
                p.addLine(to: CGPoint(x: x, y: top + amp * CGFloat(sin(Double(i) / 16 * .pi * 2 + phase))))
            }
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.closeSubpath()
            return p
        }
    }
    var body: some View {
        let w = height * 30 / 22, line = max(1.4, height * 0.105), rad = 0.33 * height
        let lens = CGRect(x: 0.60 * w - rad, y: 0.47 * height - rad, width: rad * 2, height: rad * 2)
        let ink: AnyShapeStyle = self.ink.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.foreground)
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: SSSLens.still || !alive)) { tl in
            let t = SSSLens.still ? 0.4 : tl.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                Stem().stroke(ink, style: StrokeStyle(lineWidth: line, lineCap: .round)).frame(width: w, height: height)
                let gap = line * 1.5                                          // clear glass between the rim and the white
                Fluid(level: level, phase: t * 3.2).fill(ink)
                    .frame(width: lens.width - gap * 2, height: lens.height - gap * 2).clipShape(Circle())
                    .offset(x: lens.minX + gap, y: lens.minY + gap)
                Circle().stroke(ink, style: StrokeStyle(lineWidth: line, lineCap: .round, dash: [rad * 1.2, rad * 0.37]))      // the rim, in four turning arcs: listening
                    .frame(width: lens.width, height: lens.height).rotationEffect(.degrees(t * 70))
                    .offset(x: lens.minX, y: lens.minY)
            }
            .frame(width: w, height: height, alignment: .topLeading)
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.7), value: level)
    }
}

/// The sidebar's mark: still at rest, its rim turns while the pointer is on the row.
struct SSSLensHover: View {
    var height: CGFloat
    @State private var hover = false
    var body: some View { SSSLens(level: 0, height: height, ink: nil, alive: hover).onHover { hover = $0 } }
}

// MARK: what the search shows — one answer. More only if asked for.


/// The colours of the bar: black, always, when it floats over the Mac; the window's own look on its page in Focus.
struct SSSLook {
    let ground: Color, edge: Color, ink: Color, low: Color, muted: Color, line: Color, chosen: Color, hover: Color, nsInk: NSColor
    static let bar = SSSLook(ground: .black, edge: Color.white.opacity(0.18), ink: .white, low: Site.hex(0xD0D1D2), muted: Site.hex(0x8E8E8E),
                             line: Site.hex(0x2A2A2A), chosen: Site.hex(0x232323), hover: Site.hex(0x1A1A1A), nsInk: .white)
    static var page: SSSLook { SSSLook(ground: Site.surface, edge: Site.line, ink: Site.head, low: Site.low, muted: Site.muted, line: Site.line,
                                       chosen: Site.surface2, hover: Site.surface2.opacity(0.6), nsInk: Site.light ? .black : .white) }
}

final class SSSModel: ObservableObject {
    @Published var query = "" { didSet { if query != oldValue, naming == nil {
        update(reset: true); if Date().timeIntervalSince(loaded) > 4 { reload() }       // typing after a pause re-reads what's open
        // What it has found shows as you type, the best guess chosen (his call, 2026-11-18: with nothing on screen
        // until Tab it looked dead — "Started working AFTER I pressed tab… Fix that"). Nothing typed: just the bar.
        let typed = !query.trimmingCharacters(in: .whitespaces).isEmpty
        if typed != open { withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) { open = typed } }
        if !typed { expanded = false }
    } } }
    private var loaded = Date.distantPast
    @Published var results: [SSSItem] = []
    var apart: [String: String] = [:]                           // what tells same-named results apart, by id
    @Published var selected = 0
    @Published var open = false                                 // the list under the bar: while something is typed (or after Tab with nothing typed)
    /// Everything it found, listed: only after ↓ (his rule, 2026-11-18: "the fewest number… if you want to, you can see
    /// more results, but it should really just direct your attention to what you want straight away").
    @Published var expanded = false
    @Published var leaving = false                              // going to what it found: it lifts away
    @Published var shown = false                                // the bar has arrived
    @Published var ready = false                                // the mark has had its moment: the pill is a search bar now
    @Published var shakes = 0                                   // Return with nothing to find: the bar shakes its head
    @Published var focus = 0                                    // bumped to put the caret back in the field
    @Published var tick = 0
    /// Naming a window (⌘R): the field holds the name instead of a search. Return gives it; Esc goes back.
    @Published var naming: SSSItem?
    @Published var fill = 0                                     // bumped to put the model's text into the field, chosen
    private var before = ""
    var onName: (SSSItem, String) -> Void = { i, n in SSSIndex.shared.name(i, n) }
    var limit = 6
    var emptyGoes = true                                        // nothing typed + Return: the window used before this one
    var onPick: (SSSItem) -> Void = { _ in }
    var onCancel: () -> Void = {}
    var moved = false                                           // the arrows were used: a fresh list leaves the chosen row alone
    private var icons: [String: NSImage] = [:]
    let files = SSSFiles()                                      // Open Anything: files for what's typed
    init() { files.onChange = { [weak self] in self?.update(reset: false); self?.tick &+= 1 } }
    func icon(_ path: String) -> NSImage {
        if let i = icons[path] { return i }
        let ext = (path as NSString).pathExtension
        let i = FileManager.default.fileExists(atPath: path) || ext.isEmpty ? NSWorkspace.shared.icon(forFile: path)
            : NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data); i.size = NSSize(width: 64, height: 64); icons[path] = i; return i
    }
    /// How full the lens is: nothing typed, empty; the fewer things it could mean, the fuller; one answer, full.
    var level: Double {
        let real = results.filter { $0.kind != .web }                       // the web search is always there: it isn't an answer found
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty, !real.isEmpty else { return 0 }
        return [1.0, 0.72, 0.58, 0.48, 0.4, 0.34][min(real.count, 6) - 1]
    }
    /// Whether there is something to go to for what's typed (the mark dims when there isn't).
    var match: Bool { query.trimmingCharacters(in: .whitespaces).isEmpty || !results.isEmpty }
    func update(reset: Bool) {
        let open = SSSIndex.shared.items, found: [SSSItem]
        if SSSPlaces.on {
            files.look(for: query)
            found = SSSPlaces.search(query, open: open, closed: SSSPlaces.candidates(open: open, files: files.found), limit: limit)
        } else { found = Array(SSSRank.search(query, in: open).prefix(limit)) }
        apart = SSSRank.tellApart(found.filter { $0.kind != .web }); results = found
        // Nothing typed: most recent first, and the choice starts on the one before this one.
        if reset { selected = query.isEmpty && results.count > 1 ? 1 : 0; moved = false }
        selected = min(selected, max(0, results.count - 1))
    }
    func reload() { loaded = Date(); if SSSPlaces.on { SSSPlaces.warm() }; SSSIndex.shared.refresh { [weak self] in guard let self else { return }; self.update(reset: !self.moved); self.tick &+= 1
        SSSIndex.shared.deepen { [weak self] in self?.update(reset: false); self?.tick &+= 1 } } }
    /// Tab: the next thing it could mean takes the answer's place (Shift-Tab, the one before).
    func tab(_ by: Int) {
        if !open { down(); return }
        guard results.count > 1 else { return }
        moved = true; withAnimation(.spring(response: 0.36, dampingFraction: 0.7)) { selected = (selected + by + results.count) % results.count }
    }
    /// ↓: lists everything it found; again, moves down the list.
    func down() {
        if !open { withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) { open = true } }
        if !expanded { if !results.isEmpty { expanded = true }; return }
        guard !results.isEmpty else { return }
        moved = true; selected = (selected + 1) % results.count
    }
    /// ↑: up the list; from its top, the list closes again.
    func up() {
        guard expanded else { return }
        if selected == 0 { expanded = false; return }
        moved = true; selected -= 1
    }
    func startNaming() {
        guard naming == nil, results.indices.contains(selected), SSSIndex.nameable(results[selected]) else { withAnimation(.linear(duration: 0.38)) { shakes += 1 }; return }
        let item = results[selected]
        before = query; expanded = false
        naming = item
        query = item.windowName.isEmpty ? SSSRank.suggestName(SSSIndex.shared.windowTabs(item)) : item.windowName
        fill &+= 1
    }
    func stopNaming(keep: Bool) {
        guard let item = naming else { return }
        let name = query
        naming = nil
        if keep { onName(item, name); flog("SSS: named a window (\(name.count) letters)") }
        query = before; fill &+= 1; update(reset: false); tick &+= 1
        if keep { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.update(reset: false); self?.tick &+= 1 } }
    }
    /// ⌘↩ on a file or app that isn't open: shows it in Finder. On anything else it's Return.
    func reveal() {
        guard naming == nil, results.indices.contains(selected), results[selected].kind == .place,
              let u = URL(string: results[selected].url), u.isFileURL else { submit(); return }
        NSWorkspace.shared.activateFileViewerSelecting([u]); onCancel()
    }
    /// Esc: back out of naming; otherwise, away.
    func escape() { if naming != nil { stopNaming(keep: false) } else { onCancel() } }
    func submit() {
        if naming != nil { stopNaming(keep: true); return }
        let empty = query.trimmingCharacters(in: .whitespaces).isEmpty
        flog("SSS: Return — \(query.count) letters typed, \(results.count) results, \(SSSIndex.shared.items.count) things known, list \(expanded ? "open" : "shut")")
        if results.indices.contains(selected), !(empty && !emptyGoes && !open) { onPick(results[selected]) }
        else if !empty { withAnimation(.linear(duration: 0.38)) { shakes += 1 } }
    }
}

struct SSSShake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0)) }
}

func sssFont(_ base: CGFloat, medium: Bool = false) -> NSFont {
    let size = (base * Site.standard * Site.scale).rounded()
    return NSFont(name: medium ? "Graphik-Medium" : "Graphik-Regular", size: size) ?? NSFont(name: medium ? "HelveticaNeue-Medium" : "HelveticaNeue", size: size) ?? .systemFont(ofSize: size)
}

/// The field itself: a plain line of text that hands Tab, the arrows, Return and Esc to the search.
///
/// Return reaches the search by three separate routes, because for him it did not arrive by the one (2026-11-18,
/// "I press Return" with nothing in the log): the key itself, caught before the text system sees it; the text
/// system's own "new line" command; and the field's action. Whichever comes first acts; the others are ignored.
/// Focus.log says which route it was (never what was typed).
struct SSSField: NSViewRepresentable {
    @ObservedObject var s: SSSModel
    let ink: NSColor
    func makeCoordinator() -> Keys { Keys(s) }
    func makeNSView(context: Context) -> NSTextField {
        let f = NSTextField()
        f.isBordered = false; f.drawsBackground = false; f.focusRingType = .none; f.usesSingleLineMode = true
        f.cell?.wraps = false; f.cell?.isScrollable = true; f.font = sssFont(22); f.textColor = ink; f.delegate = context.coordinator
        f.setContentHuggingPriority(.defaultLow, for: .horizontal); f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        f.target = context.coordinator; f.action = #selector(Keys.acted(_:))
        context.coordinator.watch(f)
        return f
    }
    func updateNSView(_ f: NSTextField, context: Context) {
        if f.stringValue != s.query, f.currentEditor() == nil || s.query.isEmpty { f.stringValue = s.query }   // never over what is being typed
        f.textColor = ink
        if context.coordinator.fill != s.fill {                         // the model's own text (a suggested name), chosen so typing replaces it
            context.coordinator.fill = s.fill; f.stringValue = s.query
            DispatchQueue.main.async { f.window?.makeFirstResponder(f); f.currentEditor()?.selectAll(nil) }
        }
        if context.coordinator.focus != s.focus {
            context.coordinator.focus = s.focus
            DispatchQueue.main.async { f.window?.makeFirstResponder(f); context.coordinator.plain(f, ink) }
        }
    }
    static func dismantleNSView(_ f: NSTextField, coordinator: Keys) { coordinator.unwatch() }
    final class Keys: NSObject, NSTextFieldDelegate {
        let s: SSSModel; var focus = -1, fill = 0
        private var monitor: Any?, lastReturn = Date.distantPast
        init(_ s: SSSModel) { self.s = s }
        /// A search box is not prose: no autocorrect, no completions, no predictions changing what was typed.
        func plain(_ f: NSTextField, _ ink: NSColor) {
            guard let e = f.currentEditor() as? NSTextView else { return }
            e.insertionPointColor = ink; e.allowsUndo = true
            e.isAutomaticSpellingCorrectionEnabled = false; e.isAutomaticTextCompletionEnabled = false; e.isContinuousSpellCheckingEnabled = false
            e.isAutomaticTextReplacementEnabled = false; e.isAutomaticQuoteSubstitutionEnabled = false; e.isAutomaticDashSubstitutionEnabled = false
            if #available(macOS 14.0, *) { e.inlinePredictionType = .no }
        }
        private func go(_ route: String, _ f: NSTextField?) {
            guard Date().timeIntervalSince(lastReturn) > 0.25 else { return }
            lastReturn = Date()
            if let f, f.stringValue != s.query { s.query = f.stringValue }      // text that arrived without a keystroke (dictation, paste by another app)
            flog("SSS: Return arrived by \(route)")
            s.submit()
        }
        func watch(_ f: NSTextField) {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak f] e in
                guard let self, let f, let w = f.window, e.window === w else { return e }
                let code = Int(e.keyCode), mine = f.currentEditor() != nil
                guard mine else {
                    if code == kVK_Return || code == kVK_ANSI_KeypadEnter, !f.stringValue.isEmpty {
                        flog("SSS: Return was pressed, but the search field was not the one being typed in (it was \(w.firstResponder.map { String(describing: type(of: $0)) } ?? "nothing"))")
                    }
                    return e
                }
                let composing = (f.currentEditor() as? NSTextView)?.hasMarkedText() == true
                if !composing, let editor = f.currentEditor() as? NSTextView, Keys.edit(e, editor) { return nil }
                switch code {
                case kVK_Return where !composing && e.modifierFlags.intersection([.command, .shift, .option, .control]) == .command && SSSPlaces.on:
                    self.s.reveal(); return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if composing { flog("SSS: Return finished a word being composed by the keyboard's input method; press it again to go"); return e }
                    self.go("the key", f); return nil
                case kVK_Tab where !composing && self.s.naming != nil: return nil
                case kVK_Tab where !composing: self.s.tab(e.modifierFlags.contains(.shift) ? -1 : 1); return nil
                case kVK_DownArrow where !composing: self.s.down(); return nil
                case kVK_UpArrow where !composing: self.s.up(); return nil
                case kVK_Escape where !composing: self.s.escape(); return nil
                case kVK_ANSI_R where !composing && e.modifierFlags.intersection([.command, .shift, .option, .control]) == .command: self.s.startNaming(); return nil
                default: return e
                }
            }
        }
        /// The bar has no Edit menu to route ⌘A, ⌘C, ⌘V, ⌘X, ⌘Z and ⇧⌘Z, so it sends them to the text itself, as any text box would.
        static func edit(_ e: NSEvent, _ editor: NSTextView) -> Bool {
            let mods = e.modifierFlags.intersection([.command, .shift, .option, .control])
            guard mods == .command || mods == [.command, .shift],
                  let key = e.charactersIgnoringModifiers?.lowercased() else { return false }
            let shift = mods.contains(.shift)
            switch (key, shift) {
            case ("a", false): editor.selectAll(nil)
            case ("c", false): editor.copy(nil)
            case ("x", false): editor.cut(nil)
            case ("v", false): editor.pasteAsPlainText(nil)
            case ("z", false): editor.undoManager?.undo()
            case ("z", true): editor.undoManager?.redo()
            default: return false
            }
            return true
        }
        func unwatch() { if let m = monitor { NSEvent.removeMonitor(m) }; monitor = nil }
        deinit { unwatch() }
        @objc func acted(_ f: NSTextField) {                         // the field's own action: Return ends editing
            guard let e = NSApp.currentEvent, e.type == .keyDown, [kVK_Return, kVK_ANSI_KeypadEnter].contains(Int(e.keyCode)) else { return }
            go("the field's action", f)
        }
        func controlTextDidChange(_ n: Notification) { if let f = n.object as? NSTextField { s.query = f.stringValue } }
        func controlTextDidBeginEditing(_ n: Notification) { if let f = n.object as? NSTextField { plain(f, f.textColor ?? .white) } }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            switch sel {
            case #selector(NSResponder.insertTab(_:)): s.tab(1); return true
            case #selector(NSResponder.insertBacktab(_:)): s.tab(-1); return true
            case #selector(NSResponder.moveDown(_:)): s.down(); return true
            case #selector(NSResponder.moveUp(_:)): s.up(); return true
            case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)), #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
                go("the text system", control as? NSTextField); return true
            case #selector(NSResponder.cancelOperation(_:)): s.escape(); return true
            default: return false
            }
        }
    }
}

/// A name with the typed parts brighter.
struct SSSTitle: View {
    let text: String, query: String, on: Bool, look: SSSLook
    var detail = ""                                             // what tells it from another of the same name
    var body: some View {
        let marks = SSSRank.marks(query, in: text), base = on || marks.isEmpty ? look.ink : look.low
        var out = AttributedString(), at = text.startIndex
        func piece(_ t: Substring, _ bright: Bool) {
            var a = AttributedString(String(t)); a.foregroundColor = bright ? look.ink : base; a.font = Site.font(17, bright ? .medium : .regular); out += a
        }
        for r in marks where r.lowerBound >= at { piece(text[at..<r.lowerBound], false); piece(text[r], true); at = r.upperBound }
        piece(text[at...], false)
        if !detail.isEmpty {
            var d = AttributedString("  " + detail); d.foregroundColor = on ? look.low : look.muted; d.font = Site.font(16); out += d
        }
        return Text(out).lineLimit(1).truncationMode(.middle)       // a long name keeps its start and what tells it apart
    }
}

struct SSSRow: View {
    let item: SSSItem, icon: NSImage, query: String, on: Bool, look: SSSLook
    var detail = ""
    let pick: () -> Void
    @State private var hover = false
    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: icon).resizable().interpolation(.high).frame(width: 26, height: 26)
            SSSTitle(text: item.title, query: query, on: on, look: look, detail: detail).layoutPriority(1)   // the name first: it is never cut for the sake of the right-hand note
            Spacer(minLength: 12)
            // At the right: the words around a match found inside it; else the site (a tab) or the app (a window).
            let place = SSSRank.snippet(query, item) ?? (item.kind == .tab && !item.host.isEmpty ? item.host : item.app)
            Text(place.count > 40 ? place.prefix(39) + "…" : place).font(Site.font(15)).foregroundColor(look.muted).lineLimit(1).truncationMode(.tail)
                .frame(minWidth: 70, alignment: .trailing)
            if SSSPlaces.on { SSSVerb(item: item, look: look).opacity(on ? 1 : 0) }
            else { Image(systemName: "return").font(.system(size: 11, weight: .medium)).foregroundColor(look.muted).opacity(on ? 1 : 0).frame(width: 16) }   // Return goes here
        }
        .padding(.horizontal, 14).frame(height: 42)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? look.chosen : hover ? look.hover : Color.clear))
        .contentShape(Rectangle()).onHover { hover = $0 }.onTapGesture(perform: pick)
    }
}

/// Open Anything: the word before ↩ says what Return will do. "Found" goes to something already open; "Open" opens
/// something that isn't (his ask, 2026-12-02: "I deffo want to see the word 'Open' to make clear what it will do").
struct SSSVerb: View {
    let item: SSSItem, look: SSSLook
    var body: some View {
        let opens = SSSPlaces.verb(item) == "Open"
        HStack(spacing: 5) {
            Text(SSSPlaces.verb(item)).font(Font(sssFont(13, medium: true)))
            Image(systemName: "return").font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(opens ? look.ink : look.muted).lineLimit(1).fixedSize()
        .padding(.horizontal, 10).frame(height: 26)
        .background(Capsule().fill(opens ? look.ink.opacity(0.16) : Color.clear))      // Open stands out; Found stays quiet
    }
}

/// One line of the page's box: the single answer, with how to see the others.
struct SSSHint: View {
    let text: String, look: SSSLook
    var body: some View { Text(text).font(Site.font(12.5)).foregroundColor(look.muted).lineLimit(1).fixedSize() }
}

/// The page's box in the Focus window: the mark, the field; under it the one answer (↓ shows the rest).
struct SSSBar: View {
    @ObservedObject var s: SSSModel
    let look: SSSLook
    var radius: CGFloat = 16
    var body: some View {
        VStack(spacing: 0) {
            let wide = s.ready || !s.query.isEmpty                           // the mark in the middle for a moment, as in the floating bar; then to its place
            HStack(spacing: wide ? 14 : 0) {
                SSSLens(level: s.level, height: 24, ink: look.ink, alive: !s.query.isEmpty).opacity(s.match ? 1 : 0.35).animation(.easeOut(duration: 0.18), value: s.match)
                SSSField(s: s, ink: look.nsInk).frame(maxWidth: wide ? .infinity : 0.5).frame(height: 30).opacity(wide ? 1 : 0)
            }
            .frame(maxWidth: .infinity, alignment: wide ? .leading : .center)
            .padding(.horizontal, 20).frame(height: 60)
            .animation(.spring(response: 0.42, dampingFraction: 0.66), value: wide)
            if s.open {
                Rectangle().fill(look.line).frame(height: 1)
                if s.results.isEmpty {
                    Text("Nothing open matches.").font(Site.font(16)).foregroundColor(look.muted).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20).frame(height: 50)
                } else if s.expanded {
                    VStack(spacing: 2) {
                        ForEach(Array(s.results.enumerated()), id: \.element.id) { i, item in
                            SSSRow(item: item, icon: s.icon(item.path), query: s.query, on: i == s.selected, look: look, detail: s.apart[item.id] ?? "") { s.onPick(item) }
                        }
                    }.padding(6)
                } else if s.results.indices.contains(s.selected) {
                    let item = s.results[s.selected]
                    HStack(spacing: 0) {
                        SSSRow(item: item, icon: s.icon(item.path), query: s.query, on: true, look: look, detail: s.apart[item.id] ?? "") { s.onPick(item) }
                            .id(item.id).transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                        if s.results.count > 1 { SSSHint(text: "Tab · \(s.results.count - 1) more", look: look).padding(.trailing, 14).padding(.leading, 6) }
                    }.padding(6)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(look.ground))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(look.edge, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .modifier(SSSShake(animatableData: CGFloat(s.shakes)))
        .animation(.spring(response: 0.32, dampingFraction: 0.8), value: s.results.map(\.id).joined() + "\(s.selected)\(s.expanded)")
    }
}

/// The floating bar: a small black pill with the mark in its middle, listening. Type, and it springs wider: your words,
/// then the one answer. Others wait as small icons at its end (Tab brings the next in; ↓ lists them underneath).
struct SSSIsland: View {
    @ObservedObject var s: SSSModel
    /// It stays a compact thing in the middle of the screen (his rule, 2026-11-18, of a 720-wide first try: "way too
    /// much. It cannot come anywhere near the far left"). On a 1512-wide screen its widest is under a third.
    static let idle: CGFloat = 104, typing: CGFloat = 250, full: CGFloat = 470, height: CGFloat = 60
    /// How long the mark has the pill to itself before it opens into a search bar (his ask, 2026-11-18: "after a very
    /// short period, it should immediately become a search bar… they don't have to type to do it"). A key opens it sooner.
    static let moment: TimeInterval = 0.5
    /// What the opened bar says until something is typed (his words, 2026-11-18).
    static let ask = "Type what you're looking for, and I'll find it"
    var body: some View {
        let look = SSSLook.bar, typed = !s.query.trimmingCharacters(in: .whitespaces).isEmpty
        let wide = typed || s.ready, asking = wide && s.query.isEmpty
        let askWidth = (SSSIsland.ask as NSString).size(withAttributes: [.font: sssFont(15)]).width + 10
        let naming = s.naming
        let item = naming == nil && typed && s.results.indices.contains(s.selected) ? s.results[s.selected] : nil
        let textWidth = min(120, max(44, (s.query as NSString).size(withAttributes: [.font: sssFont(22)]).width + 16))
        HStack(spacing: wide ? 11 : 0) {
            SSSLens(level: s.level, height: 26, ink: look.ink, alive: s.shown).opacity(typed && item == nil && naming == nil ? 0.4 : 1)
            SSSField(s: s, ink: look.nsInk).frame(width: !wide ? 0.5 : naming != nil ? SSSIsland.full - 160 : asking ? askWidth : item == nil ? SSSIsland.typing - 110 : textWidth, height: 30).opacity(wide ? 1 : 0)   // there from the start (it takes the first key), unseen until the pill opens
                .overlay(alignment: .leading) {
                    if asking { Text(SSSIsland.ask).font(Font(sssFont(15))).foregroundColor(look.muted).lineLimit(1).fixedSize().padding(.leading, 3).allowsHitTesting(false).transition(.opacity) }
                }
            if let naming {                                                    // naming its window: the name, whose window, and Return
                Image(nsImage: s.icon(naming.path)).resizable().interpolation(.high).frame(width: 24, height: 24)
                Image(systemName: "return").font(.system(size: 12, weight: .medium)).foregroundColor(look.muted)
            }
            if let item {
                Rectangle().fill(Site.hex(0x3A3A3A)).frame(width: 1, height: 28)
                HStack(spacing: 11) {
                    Image(nsImage: s.icon(item.path)).resizable().interpolation(.high).frame(width: 30, height: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        SSSTitle(text: item.title, query: s.query, on: true, look: look)
                        let place = item.kind == .tab && !item.host.isEmpty ? item.host : item.app
                        Text(s.apart[item.id] ?? SSSRank.snippet(s.query, item) ?? (item.windowSummary.isEmpty ? place : item.windowSummary + " · " + place))
                            .font(Site.font(13)).foregroundColor(look.muted).lineLimit(1)
                    }
                }
                .id(item.id).transition(.asymmetric(insertion: .scale(scale: 0.6, anchor: .leading).combined(with: .opacity), removal: .opacity))
                Spacer(minLength: 4)
                if s.results.filter({ $0.kind != .web }).count > 1 || item.kind == .web && s.results.count > 1 {   // the others, waiting
                    HStack(spacing: -7) {
                        ForEach(Array(s.results.enumerated()).filter { $0.offset != s.selected && $0.element.kind != .web }.prefix(3), id: \.element.id) { _, o in
                            Image(nsImage: s.icon(o.path)).resizable().interpolation(.high).frame(width: 20, height: 20)
                                .padding(1.5).background(Circle().fill(Color.black))
                        }
                    }.opacity(0.8).layoutPriority(2)
                }
                if SSSPlaces.on { SSSVerb(item: item, look: look).layoutPriority(2) }   // Open Anything: what Return will do (never cut: the title gives way)
                else if s.results.count < 2 {
                    Image(systemName: "return").font(.system(size: 12, weight: .medium)).foregroundColor(look.muted)
                }
            }
        }
        .padding(.leading, wide ? 20 : 0).padding(.trailing, wide ? 16 : 0)
        .frame(width: !wide ? SSSIsland.idle : naming != nil ? SSSIsland.full : asking ? askWidth + 110 : item == nil ? SSSIsland.typing : SSSIsland.full + (SSSPlaces.on ? 110 : 0), height: SSSIsland.height, alignment: wide ? .leading : .center)
        .background(Capsule().fill(Color.black))
        .overlay(Capsule().stroke(look.edge, lineWidth: 1))
        .clipShape(Capsule())
        .modifier(SSSShake(animatableData: CGFloat(s.shakes)))
        .animation(.spring(response: 0.42, dampingFraction: 0.66), value: wide)
        .animation(.spring(response: 0.42, dampingFraction: 0.66), value: asking)
        .animation(.spring(response: 0.42, dampingFraction: 0.66), value: naming?.id)
        .animation(.spring(response: 0.42, dampingFraction: 0.66), value: item?.id)
    }
}

// MARK: the floating bar — the shortcut (or the menu) opens it, in the centre of the screen

final class SSSPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// The whole floating thing: its name, the pill, and (only after ↓) the rest of what it found. It bounces in and
/// lifts away towards what it found.
struct SSSStage: View {
    @ObservedObject var s: SSSModel
    static let top: CGFloat = 14, caption: CGFloat = 16, gap: CGFloat = 12
    /// From the top of the panel to the middle of the pill: what is placed at the middle of the screen.
    static var pillCentre: CGFloat { top + caption + gap + SSSIsland.height / 2 }
    var body: some View {
        VStack(spacing: SSSStage.gap) {
            Text("SUPER SMART SEARCH").font(Site.font(10.5, .medium)).tracking(2.6).foregroundColor(.white.opacity(0.92))
                .padding(.horizontal, 11).frame(height: SSSStage.caption + 6)
                .background(Capsule().fill(Color.black.opacity(0.88)))             // on its own black tab: it reads over a white page too
                .frame(height: SSSStage.caption)
            SSSIsland(s: s).shadow(color: .black.opacity(0.55), radius: 26, y: 14)
            if s.expanded && !s.results.isEmpty {
                VStack(spacing: 2) {
                    ForEach(Array(s.results.enumerated()), id: \.element.id) { i, item in
                        SSSRow(item: item, icon: s.icon(item.path), query: s.query, on: i == s.selected, look: .bar, detail: s.apart[item.id] ?? "") { s.onPick(item) }
                    }
                }
                .padding(6).frame(width: 560)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(SSSLook.bar.edge, lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 22, y: 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.8), value: s.expanded)
        .scaleEffect(s.shown ? 1 : (s.leaving ? 1.08 : 0.5), anchor: UnitPoint(x: 0.5, y: 0.18)).opacity(s.shown ? 1 : 0).offset(y: s.leaving ? -16 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).padding(.top, SSSStage.top)
        .preferredColorScheme(.dark)
    }
}

final class SSSController: NSObject, NSWindowDelegate {
    static let shared = SSSController()
    static let width: CGFloat = 600
    private var going = false
    private var opens = 0                                       // which showing this is: a late timer from an earlier one does nothing
    let model = SSSModel()
    private var panel: SSSPanel?
    private var leaving = false
    var onHide: (() -> Void)?                                   // the stand-alone try-out quits when the bar goes
    var shown: Bool { panel?.isVisible == true && !leaving }
    private var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func toggle() { if shown { hide() } else { show() } }
    func show() {
        let height = SSSStage.pillCentre + SSSIsland.height / 2 + SSSStage.gap + CGFloat(model.limit) * 44 + 14 + 90   // the list at its tallest, and room for the shadow
        if panel == nil {
            let p = SSSPanel(contentRect: NSRect(x: 0, y: 0, width: SSSController.width + 100, height: height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.level = .modalPanel
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]; p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false
            p.appearance = NSAppearance(named: .darkAqua); p.delegate = self
            p.contentView = NSHostingView(rootView: SSSStage(s: model))
            model.onPick = { [weak self] item in self?.go(item) }
            model.onCancel = { [weak self] in self?.hide() }
            panel = p
        }
        guard let p = panel else { return }
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let v = screen?.frame {                                              // the pill's middle on the screen's middle (his ask, 2026-11-18)
            p.setFrameOrigin(NSPoint(x: v.midX - p.frame.width / 2, y: v.midY + SSSStage.pillCentre - p.frame.height))
        }
        leaving = false
        model.open = false; model.expanded = false; model.leaving = false; model.query = ""; model.update(reset: true); model.shown = false; model.focus &+= 1
        model.ready = still; opens &+= 1
        p.makeKeyAndOrderFront(nil); p.orderFrontRegardless()
        if still { model.shown = true } else { withAnimation(.spring(response: 0.4, dampingFraction: 0.58)) { model.shown = true } }   // it bounces in
        let mine = opens                                                        // the mark alone for a moment, then the search bar, typed in or not
        DispatchQueue.main.asyncAfter(deadline: .now() + SSSIsland.moment) { [weak self] in
            guard let self, self.opens == mine, self.shown else { return }
            self.model.ready = true
        }
        model.reload()                                                          // what was there last time is ready at once; the fresh list follows
    }
    /// Fades the bar out, then takes the panel away.
    private func leave(_ after: @escaping () -> Void = {}) {
        guard panel?.isVisible == true, !leaving else { return }
        leaving = true
        if still { model.shown = false } else { withAnimation(.easeIn(duration: 0.2)) { model.leaving = going; model.shown = false } }
        DispatchQueue.main.asyncAfter(deadline: .now() + (still ? 0 : 0.21)) { [weak self] in
            guard let self else { return }
            self.panel?.orderOut(nil); self.leaving = false; after()
        }
    }
    func hide() { leave { [weak self] in self?.onHide?() } }
    func go(_ item: SSSItem) {
        SSSIndex.shared.open(item)                                              // at once: the bar is already leaving
        going = true; defer { going = false }
        leave { [weak self] in DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self?.onHide?() } }
    }
    func windowDidResignKey(_ notification: Notification) { hide() }             // a click anywhere else puts it away
}

// MARK: the shortcut and the menu

extension Focus {
    /// Super Smart Search: ⌘⇧S by default (his choice, 2026-11-18), beside ⌘⇧F for sessions and ⌘⇧E for this app.
    var sssMods: Int { get { store.object(forKey: "sssModsS") as? Int ?? modifierChoices[0].mods } set { store.set(newValue, forKey: "sssModsS"); applyShortcuts() } }
    var sssKey: String { label(sssMods) + "S" }
    /// The menu's line: the same thing the shortcut opens (once the menu has closed).
    /// Pro only (his rule, 2026-11-18: "if you're in basic mode, it shouldn't open"): on Basic the shortcut and the menu
    /// line open its page in the Focus window instead, greyed, with the plans right there.
    @objc func openSSS() {
        if DesktopModel.gated {
            if SSSController.shared.shown { SSSController.shared.hide() }
            openDesktop(); desktop.model?.selection = Page.sss; return
        }
        // Already looking at its page in the Focus window: the caret goes to that box (a second bar over it would be two of the same thing).
        if desktop.shown, NSApp.isActive, desktop.window?.isKeyWindow == true, desktop.model?.selection == Page.sss, !SSSController.shared.shown {
            NotificationCenter.default.post(name: SSSPage.focusBox, object: nil); return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { SSSController.shared.toggle() }
    }
    @objc func pickSSSKey(_ s: NSMenuItem) { sssMods = s.tag }
}

// MARK: its page in the desktop app — the header, the bar, one line

struct SSSPage: View {
    static let focusBox = Notification.Name("focus.sss.focusBox")
    @ObservedObject var m: DesktopModel
    @StateObject private var s = SSSModel()
    @State private var anything = SSSPlaces.on
    var body: some View {
        let _ = s.tick
        PageFrame(title: "Super Smart Search", text: "", locked: m, lockedText: "Unlock Super Smart Search by upgrading to Pro.") {
            SSSBar(s: s, look: .page, radius: 12).padding(.top, 6)
            Text("Type anything — tab name, contents, window — and SSS will find wherever it's running and open it.")
                .font(Site.font(15)).foregroundColor(Site.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 12).padding(.horizontal, 2)
            SettingLine(title: "Open Anything", note: "Experimental. Also finds apps, files and settings that aren't open.") {
                Choice(options: ["Off", "On"], selected: anything ? 1 : 0) { i in SSSPlaces.on = i == 1; anything = i == 1; s.update(reset: false); s.tick &+= 1 }
            }.padding(.top, 8)
            // Permissions are asked for only when one is the reason a search just found nothing (his rule, 2026-11-18:
            // "users shouldn't have to click a bunch of accessibility stuff unless it is absolutely necessary").
            // Tabs need none of this once the browser has been allowed; windows of other apps need Accessibility.
            if s.shakes > 0 && SSSIndex.fixture == nil {
                if !SSSIndex.shared.tabsWaiting.isEmpty {
                    SettingLine(title: "Browser tabs", note: "Allow Focus to read the tabs open in your browser.") {
                        SiteButton("Allow…") { SSSIndex.shared.askTabs { s.update(reset: false); s.tick &+= 1 } }
                    }.padding(.top, 14)
                } else if !SSSIndex.windowsAllowed {
                    SettingLine(title: "Windows", note: "Nothing found in your tabs. To search other apps' windows too, allow Focus in Accessibility.") {
                        SiteButton("Allow…") { SSSIndex.askWindows() }
                    }.padding(.top, 14)
                }
            }
        }
        .onAppear {
            s.emptyGoes = false
            s.onPick = { item in SSSIndex.shared.open(item); s.open = false; s.query = "" }
            s.onCancel = { withAnimation(.easeOut(duration: 0.15)) { s.open = false }; s.query = "" }
            if renderArgs.contains("open") { s.open = true }
            if let q = renderArgs.first(where: { $0.hasPrefix("query=") }) { s.query = String(q.dropFirst(6)) }
            s.update(reset: true); s.reload(); s.focus &+= 1
            s.ready = SSSLens.still
            DispatchQueue.main.asyncAfter(deadline: .now() + SSSIsland.moment) { s.ready = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in s.reload() }   // back from System Settings
        .onReceive(NotificationCenter.default.publisher(for: SSSPage.focusBox)) { _ in s.focus &+= 1; s.reload() }
    }
}

// MARK: renders and tests

/// A made-up desk, so pictures and tests never depend on (or show) what is really open.
func sssFixture() -> [SSSItem] {
    let ws = NSWorkspace.shared
    func path(_ id: String) -> String { ws.urlForApplication(withBundleIdentifier: id)?.path ?? "/System/Applications/Utilities/Terminal.app" }
    let browser = ws.urlForApplication(withBundleIdentifier: "com.google.Chrome") != nil ? ("Google Chrome", "com.google.Chrome") : ("Safari", "com.apple.Safari")
    func tab(_ n: Int, _ title: String, _ url: String, _ order: Int) -> SSSItem {
        SSSItem(id: "t:\(n)", kind: .tab, title: title, app: browser.0, bundle: browser.1, pid: 1, path: path(browser.1), url: url, window: 1, tab: n, order: order)
    }
    func win(_ n: Int, _ title: String, _ app: String, _ id: String, _ order: Int) -> SSSItem {
        SSSItem(id: "w:\(n)", kind: .window, title: title, app: app, bundle: id, pid: pid_t(n + 1), path: path(id), order: order)
    }
    return [
        win(1, "Focus — sss.swift", "Terminal", "com.apple.Terminal", 0),
        tab(1, "Invoice INV-2041 – Stripe Dashboard", "https://dashboard.stripe.com/invoices/in_1Q", 1),
        tab(2, "Pull requests · Labern/Clean", "https://github.com/Labern/Clean/pulls", 21),
        tab(3, "Café menu ideas – Google Docs", "https://docs.google.com/document/d/1x", 22),
        { var t = tab(4, "Checkout — Paradoxica", "https://paradoxica.co.uk/focus/checkout/", 23)
          t.text = "Focus Pro\nPay £50 once, yours forever.\nApple Pay · Google Pay · PayPal\nEarly adopter code applied"; t.grep = SSSRank.fold(t.text); return t }(),
        tab(5, "Weather for London", "https://www.bbc.co.uk/weather/2643743", 24),
        win(2, "Kitten weights 2026", "Notes", "com.apple.Notes", 2),
        win(3, "Downloads", "Finder", "com.apple.finder", 3),
        win(4, "Budget November.numbers", "Numbers", "com.apple.iWork.Numbers", 4),
        win(5, "Screenplay draft 4.pdf", "Preview", "com.apple.Preview", 5),
        tab(6, "Fasthosts Control Panel", "https://admin.fasthosts.co.uk/AdvancedDNS/1143680759", 25),
        tab(7, "Fasthosts Control Panel", "https://login.admin.fasthosts.co.uk/Account/Login?ReturnUrl=%2F", 26),
        SSSItem(id: "a:9", kind: .app, title: "Music", app: "Music", bundle: "com.apple.Music", pid: 9, path: path("com.apple.Music"), order: 6),
    ]
}

/// Made-up closed things for renders and tests: an app that isn't running, files, and the real settings panes.
func sssPlacesFixture() -> [SSSItem] {
    let ws = NSWorkspace.shared
    func app(_ id: String, _ name: String) -> SSSItem? {
        guard let u = ws.urlForApplication(withBundleIdentifier: id) else { return nil }
        return SSSItem(id: "p:" + u.path, kind: .place, title: name, app: "Applications", bundle: id, pid: 0, path: u.path, url: u.absoluteString, order: 50)
    }
    func file(_ n: Int, _ name: String, _ place: String) -> SSSItem {
        let path = "/Users/you/" + place + "/" + name
        return SSSItem(id: "f:\(n)", kind: .place, title: name, app: place + (n == 1 ? " · opened yesterday" : ""), bundle: "", pid: 0, path: path,
                       url: URL(fileURLWithPath: path).absoluteString, order: 30 + n)
    }
    return [app("com.apple.calculator", "Calculator"), app("com.apple.iWork.Keynote", "Keynote"), app("com.apple.Maps", "Maps")].compactMap { $0 }
        + [file(1, "Q3 Budget.numbers", "Documents"), file(2, "Ferry timetable.pdf", "Downloads"), file(3, "Paradox notes.txt", "Documents")]
        + SSSPlaces.settings
}

/// `Focus --render-sss FILE [query=…] [look=light] [live]`: the floating panel drawn off-screen.
func renderSSS(to file: String) -> NSBitmapImageRep? {
    _ = NSApplication.shared
    let live = renderArgs.contains("live")
    SSSIndex.fixture = live ? nil : sssFixture()
    if renderArgs.contains("anything") { SSSPlaces.fixtureOn = true; if !live { SSSPlaces.fixture = sssPlacesFixture() } }
    let s = SSSModel()
    if live {
        var done = false; SSSIndex.shared.refresh { done = true }
        let until = Date().addingTimeInterval(6); while !done && Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    } else { SSSIndex.shared.refresh() }
    s.query = renderArgs.first { $0.hasPrefix("query=") }.map { String($0.dropFirst(6)) } ?? ""
    if live && SSSPlaces.on {                                                   // the real Mac's closed things: its apps, then files for the words
        SSSPlaces.warm(); RunLoop.main.run(until: Date().addingTimeInterval(1.5)); s.update(reset: true)
        RunLoop.main.run(until: Date().addingTimeInterval(2.5))
    }
    s.update(reset: true); s.shown = true; s.ready = !renderArgs.contains("mark"); if renderArgs.contains("open") { s.open = true; s.expanded = true }
    if renderArgs.contains("naming") { s.startNaming() }
    let size = NSSize(width: SSSController.width + 100, height: SSSStage.pillCentre + SSSIsland.height / 2 + SSSStage.gap + CGFloat(s.limit) * 44 + 104)
    let view = SSSStage(s: s).padding(.top, 20)
        .background(Site.hex(0x4A4A4A))                                         // a mid grey stands in for the desktop behind
    let host = NSHostingView(rootView: view)
    let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    w.appearance = NSAppearance(named: Site.light ? .aqua : .darkAqua); w.contentView = host
    host.frame = NSRect(origin: .zero, size: size); host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
    host.cacheDisplay(in: host.bounds, to: rep)
    if !file.isEmpty { try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: file)) }
    return rep
}

/// `Focus --selftest-sss`: the search itself, on a made-up desk. Opens nothing, reads nothing real, changes no setting.
/// Prints in the stress harness's format so test.sh collects it.
func sssSelfTest() -> Int32 {
    var failures = 0
    func check(_ n: Int, _ name: String, _ ok: Bool, _ detail: String) {
        if !ok { failures += 1 }
        print("stress: \(ok ? "PASS" : "FAIL")  \(n). \(name) — \(detail)")
    }
    let desk = sssFixture()
    func top(_ q: String) -> String { SSSRank.search(q, in: desk).first?.title ?? "(nothing)" }
    func found(_ q: String) -> [String] { SSSRank.search(q, in: desk).map(\.title) }
    check(201, "SSS: a word finds its window", top("budget").hasPrefix("Budget"), top("budget"))
    check(202, "SSS: a typo still finds it", top("invioce").hasPrefix("Invoice") && top("screnplay").hasPrefix("Screenplay"), "invioce → \(top("invioce")); screnplay → \(top("screnplay"))")
    check(203, "SSS: the start of a word is enough", top("kit").hasPrefix("Kitten") && top("down").hasPrefix("Downloads"), "kit → \(top("kit")); down → \(top("down"))")
    check(204, "SSS: words in any order, across name, app and address", top("stripe inv").hasPrefix("Invoice") && top("clean pull").hasPrefix("Pull requests"), "stripe inv → \(top("stripe inv")); clean pull → \(top("clean pull"))")
    check(205, "SSS: a site's name finds a tab whose title doesn't say it", top("github").hasPrefix("Pull requests") && top("bbc").hasPrefix("Weather"), "github → \(top("github")); bbc → \(top("bbc"))")
    check(206, "SSS: accents don't matter", top("cafe").hasPrefix("Café"), top("cafe"))
    check(207, "SSS: initials work", top("sd").hasPrefix("Invoice") || top("sd").hasPrefix("Screenplay"), "sd → \(top("sd"))")
    check(208, "SSS: nonsense finds nothing", found("zzqxv").isEmpty && found("budget zzqxv").isEmpty, "\(found("zzqxv").count) results")
    let all = SSSRank.search("", in: desk)
    check(209, "SSS: nothing typed lists everything, most recent first", all.count == desk.count && all.map(\.order) == all.map(\.order).sorted(), "\(all.count) of \(desk.count)")
    let browser = found("chrome").isEmpty ? "safari" : "chrome"
    check(210, "SSS: an app's name lists all of its tabs", found(browser).count == 7, "\(found(browser).count) for “\(browser)”")
    let rec = "71\u{1F}1\u{1F}1\u{1F}false\u{1F}Inbox\u{1F}https://mail.example.com/\u{1E}71\u{1F}1\u{1F}2\u{1F}true\u{1F}Docs, with a comma\u{1F}https://docs.example.com/a\u{1E}9\u{1F}2\u{1F}1\u{1F}true\u{1F}\u{1F}about:blank\u{1E}"
    let tabs = SSSIndex.parseTabs(rec, app: "Browser", bundle: "b", pid: 1, path: "/", front: 4)
    check(211, "SSS: a browser's answer becomes its tabs, the current one ranked with its window",
          tabs.count == 3 && tabs[1].order == 4 && tabs[0].order > tabs[1].order && tabs[1].window == 71 && tabs[1].tab == 2 && tabs[1].host == "docs.example.com" && tabs[2].title == "about:blank",
          "\(tabs.count) tabs; orders \(tabs.map(\.order))")
    check(215, "SSS: a window's name drops its app's name from the end", SSSIndex.plainTitle("Inbox - Google Chrome", app: "Google Chrome") == "Inbox" && SSSIndex.plainTitle("Google Chrome", app: "Google Chrome") == "Google Chrome" && SSSIndex.plainTitle("", app: "Notes") == "Notes", SSSIndex.plainTitle("Inbox - Google Chrome", app: "Google Chrome"))
    // The scripts must be ones each installed browser understands: compiled against its own dictionary (nothing is sent to it).
    let installed = (SSSIndex.chromium + SSSIndex.safari).filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    var bad: [String] = []
    for b in installed {
        let probe = SSSItem(id: "t", kind: .tab, title: "x", app: "x", bundle: b, pid: 1, path: "/", window: 1, tab: 1)
        for src in [SSSIndex.tabScript(b), SSSIndex.openScript(probe)] {
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
            p.arguments = ["-o", NSTemporaryDirectory() + "focus-sss-\(UUID().uuidString).scpt", "-e", src]; p.standardError = Pipe(); p.standardOutput = Pipe()
            try? p.run(); p.waitUntilExit(); try? FileManager.default.removeItem(atPath: p.arguments![1])
            if p.terminationStatus != 0 { bad.append(b) }
        }
    }
    check(214, "SSS: every installed browser understands its tab scripts", bad.isEmpty && !installed.isEmpty, installed.map { $0.components(separatedBy: ".").last ?? $0 }.joined(separator: ", ") + (bad.isEmpty ? "" : " — failed: \(bad)"))
    // The pictures. The bar shows no list until Tab asks for one; then the best guesses are under it. The bar is
    // black with white text whatever the window's look.
    func ink(_ opts: [String]) -> (bar: Int, below: Int) {
        let saved = renderArgs; renderArgs = ["Focus", "--render-sss", ""] + opts
        let rep = renderSSS(to: ""); renderArgs = saved
        guard let rep else { return (0, 0) }
        let s = CGFloat(rep.pixelsWide) / (SSSController.width + 100)          // pixels per point
        func bright(_ ys: Range<Int>) -> Int {
            var n = 0
            for y in stride(from: ys.lowerBound, to: ys.upperBound, by: 2) { for x in stride(from: Int(70 * s), to: rep.pixelsWide - Int(70 * s), by: 2) {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                if 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent > 0.8 { n += 1 }
            } }
            return n
        }
        return (bright(Int(58 * s)..<Int(128 * s)), bright(Int(140 * s)..<Int(400 * s)))   // the pill; under the pill
    }
    for look in ["dark", "light"] {
        let idle = ink(["look=\(look)"]), typed = ink(["look=\(look)", "query=in"]), more = ink(["look=\(look)", "query=in", "open"])
        check(look == "dark" ? 212 : 213, "SSS: one answer in the pill and nothing under it; ↓ lists the rest (\(look) look)",
              idle.below == 0 && typed.below == 0 && typed.bar > idle.bar + 150 && more.below > 200,
              "in the pill: \(idle.bar) idle, \(typed.bar) with an answer; under it: \(typed.below) with an answer, \(more.below) after ↓")
    }
    // Typing gives one answer; Tab brings the next; ↓ lists them all, ↑ from the top closes the list; Return goes;
    // an empty box shows nothing; nothing found shakes. The lens is empty with nothing typed and full on one answer.
    SSSIndex.fixture = desk; SSSIndex.shared.refresh()
    let tm = SSSModel(); var went: [String] = []; tm.onPick = { went.append($0.title) }
    let l0 = tm.level; tm.query = "in"; let one = tm.open && !tm.expanded, first = tm.selected, lMany = tm.level
    tm.tab(1); let second = tm.selected; tm.down(); let listed = tm.expanded; tm.up(); tm.up(); let shut = !tm.expanded
    tm.tab(1); tm.submit()
    tm.query = "budget"; let lOne = tm.level
    tm.query = ""; let closes = !tm.open && !tm.expanded
    tm.query = "zzqxv"; let shakes = tm.shakes; tm.submit()
    check(216, "SSS: one answer; Tab brings the next; ↓ lists all, ↑ closes; Return goes; the lens fills as it narrows",
          one && first == 0 && second == 1 && listed && shut && went.count == 1 && closes && tm.shakes == shakes + 1 && l0 == 0 && lMany > 0 && lMany < 1 && lOne == 1 && tm.level == 0,
          "one answer \(one); chosen \(first) then \(second); listed \(listed); closed \(shut); went to \(went); lens \(l0) → \(lMany) → \(lOne)")
    // Contents: a word that is only inside a page finds it, the row shows the words around it, and a name still wins.
    let inPage = SSSRank.search("paypal", in: desk), snip = inPage.first.flatMap { SSSRank.snippet("paypal", $0) } ?? ""
    var named = desk[2]; named.id = "t:named"; named.title = "PayPal: Summary"
    let both = SSSRank.search("paypal", in: desk + [named])
    check(218, "SSS: a word inside a page finds it; the name of a page still comes first",
          inPage.first?.title.hasPrefix("Checkout") == true && snip.lowercased().contains("paypal") && both.first?.title == "PayPal: Summary" && SSSRank.search("pa", in: desk).allSatisfy { !$0.title.hasPrefix("Checkout") || true },
          "paypal → \(inPage.first?.title ?? "(nothing)") · “\(snip)”; with a tab named PayPal: \(both.first?.title ?? "?") first")
    var hidden = desk[4]; hidden.secret = true
    check(219, "SSS: page scripts compile for every installed browser",
          installed.allSatisfy { b in
              let probe = SSSItem(id: "t", kind: .tab, title: "x", app: "x", bundle: b, pid: 1, path: "/", window: 1, tab: 1)
              let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
              p.arguments = ["-o", NSTemporaryDirectory() + "focus-sss-\(UUID().uuidString).scpt", "-e", SSSIndex.pageScript(probe)]; p.standardError = Pipe(); p.standardOutput = Pipe()
              try? p.run(); p.waitUntilExit(); try? FileManager.default.removeItem(atPath: p.arguments![1]); return p.terminationStatus == 0
          } && hidden.secret, installed.map { $0.components(separatedBy: ".").last ?? $0 }.joined(separator: ", "))
    // Pro only: seen as Basic, the page is locked (the plans' button is drawn, the bar is greyed); as Pro it is not.
    func pageInk(_ opts: [String]) -> Int {
        let file = NSTemporaryDirectory() + "focus-sss-\(UUID().uuidString).png", saved = renderArgs
        renderArgs = ["Focus", "--render-desktop", file, "sss", "clean", "look=dark"] + opts
        defer { renderArgs = saved; try? FileManager.default.removeItem(atPath: file) }
        renderDesktop(to: file, mode: false)
        guard let rep = NSBitmapImageRep(data: (try? Data(contentsOf: URL(fileURLWithPath: file))) ?? Data()) else { return -1 }
        let s = CGFloat(rep.pixelsWide) / 1000; var n = 0
        for y in stride(from: Int(190 * s), to: Int(330 * s), by: 2) { for x in stride(from: Int(340 * s), to: Int(960 * s), by: 2) {
            guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
            if 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent > 0.85 { n += 1 }
        } }
        return n
    }
    let asBasic = pageInk(["viewas=free", "tier=free"]), asPro = pageInk(["licensed"])
    check(220, "SSS: on Basic its page is locked, with Upgrade to Pro; on Pro it is open", asBasic > asPro + 400 && asPro >= 0, "bright samples where the unlock line sits: Basic \(asBasic), Pro \(asPro)")
    // Two tabs with one name are told apart: by where in the site each is, or by each page's own heading when it was read.
    let twins = SSSRank.search("fasthosts", in: desk), apart = SSSRank.tellApart(twins)
    var h1 = twins; for i in h1.indices { h1[i].heading = i == 0 ? "paradoxica.co.uk" : "Log in" }
    let byHead = SSSRank.tellApart(h1)
    check(221, "SSS: two tabs with the same name are told apart",
          twins.count == 2 && Set(twins.compactMap { apart[$0.id] }) == ["Advanced DNS", "Account › Login"] && Set(h1.compactMap { byHead[$0.id] }) == ["paradoxica.co.uk", "Log in"]
          && SSSRank.tellApart(Array(desk.prefix(5))).isEmpty,
          "by address: \(twins.compactMap { apart[$0.id] }); by heading: \(h1.compactMap { byHead[$0.id] })")
    // The mark has the pill to itself for a moment; then the pill is a search bar, with nothing typed.
    func pill(_ opts: [String]) -> Int {
        let saved = renderArgs; renderArgs = ["Focus", "--render-sss", ""] + opts
        let rep = renderSSS(to: ""); renderArgs = saved
        guard let rep else { return 0 }
        let s = CGFloat(rep.pixelsWide) / (SSSController.width + 100), y = Int((20 + SSSStage.pillCentre - 22) * s); var n = 0
        for x in 0..<rep.pixelsWide {
            guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
            if 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent < 0.03 { n += 1 }
        }
        return Int(CGFloat(n) / s)
    }
    let alone = pill(["mark"]), bar = pill([])
    check(222, "SSS: the mark alone for a moment, then a search bar without a key pressed", alone > 40 && alone <= Int(SSSIsland.idle) && bar > alone + 120 && bar <= Int(SSSIsland.full) && SSSIsland.moment <= 0.6,
          "the pill is \(alone) pt across with the mark alone, \(bar) pt as a search bar, after \(SSSIsland.moment) s")
    // An app's own name, typed, is that app: before tabs that mention it, however recently they were used.
    let ownName = [SSSItem(id: "t:1", kind: .tab, title: "Brand · PARADOX", app: "Google Chrome", bundle: "com.google.Chrome", pid: 1, path: "/", url: "https://paradoxica.uk/brand", window: 1, tab: 1, order: 0),
                 SSSItem(id: "t:2", kind: .tab, title: "Paradox of choice", app: "Google Chrome", bundle: "com.google.Chrome", pid: 1, path: "/", url: "https://example.com/p", window: 1, tab: 2, order: 1),
                 SSSItem(id: "a:2", kind: .app, title: "PARADOX", app: "PARADOX", bundle: "x.paradox", pid: 2, path: "/", order: 300)]
    let byName = SSSRank.search("paradox", in: ownName).first?.id ?? "", byPart = SSSRank.search("parad", in: ownName).map(\.id), other = SSSRank.search("brand", in: ownName).first?.id ?? ""
    check(223, "SSS: an app's own name finds the app, before tabs that mention it", byName == "a:2" && byPart.contains("a:2") && byPart.count == 3 && other == "t:1", "paradox → \(byName); parad lists \(byPart.count); brand → \(other)")
    // Of three things that all say the word, the one most about it first: by what each says inside.
    func page(_ id: String, _ title: String, _ head: String, _ text: String, _ order: Int) -> SSSItem {
        var i = SSSItem(id: id, kind: .tab, title: title, app: "Google Chrome", bundle: "com.google.Chrome", pid: 1, path: "/", url: "https://example.com/\(id)", window: 1, tab: 1, order: order)
        i.text = text; i.grep = SSSRank.fold(text); i.heading = head; return i
    }
    let filler = String(repeating: "Some other words about the weather, trains and lunch. ", count: 40)
    let three = [page("news", "Paradox news · Daily", "Today", filler + "A paradox, once.", 0),
                 page("shop", "Shop · PARADOX", "Basket", filler, 1),
                 page("brand", "Brand · PARADOX", "The PARADOX brand", "PARADOX is the house. The PARADOX lockup, PARADOX colours, the PARADOX mark. " + filler, 2)]
    let pick = SSSRank.search("paradox", in: three).map(\.id), phrase = SSSRank.search("paradox lockup", in: three).first?.id ?? ""
    check(224, "SSS: of things that all say the word, the one most about it comes first", pick.first == "brand" && pick.count == 3 && phrase == "brand",
          "paradox → \(pick); paradox lockup → \(phrase)")
    // A window's name: suggested as "Summary | Tab | Tab…", found by search, given with ⌘R.
    func ctab(_ n: Int, _ title: String, _ url: String) -> SSSItem {
        SSSItem(id: "c:\(n)", kind: .tab, title: title, app: "Google Chrome", bundle: "com.google.Chrome", pid: 1, path: "/", url: url, window: 7, tab: n, order: n)
    }
    let brandTabs = [ctab(1, "Brand · ★★★★★ × PARADOX", "https://paradoxica.uk/brand"), ctab(2, "Shop · PARADOX", "https://paradoxica.uk/shop"),
                     ctab(3, "PARADOX Designer", "https://claude.ai/x"), ctab(4, "Lockup — PARADOX", "https://paradoxica.uk/lockup"),
                     ctab(5, "Colours · PARADOX", "https://paradoxica.uk/c"), ctab(6, "Type · PARADOX", "https://paradoxica.uk/t"), ctab(7, "Icons · PARADOX", "https://paradoxica.uk/i")]
    let mixed = [ctab(1, "Pull requests · Labern/Clean", "https://github.com/Labern/Clean/pulls"), ctab(2, "Invoice INV-2041 – Stripe Dashboard", "https://dashboard.stripe.com/x")]
    let n1 = SSSRank.suggestName(brandTabs), n2 = SSSRank.suggestName(mixed)
    let parts = n1.components(separatedBy: " | ")
    check(225, "SSS: a window's suggested name is a short summary, then each tab, five at most", parts.first == "PARADOX" && parts.count == 7 && parts[1] == "Brand" && parts[3] == "Designer" && parts.last == "+2" && n2 == "Github & Stripe | Pull requests | Invoice INV-2041",
          "\(n1) · \(n2)")
    var namedDesk = desk.filter { $0.kind != .tab }
    namedDesk += brandTabs.prefix(2).map { var t = $0; t.windowName = "Clients | Brand | Shop"; return t }
    namedDesk.append(ctab(9, "Weather", "https://bbc.co.uk/weather"))
    let byWindow = SSSRank.search("clients", in: namedDesk).map(\.id), byTab = SSSRank.search("shop", in: namedDesk).first?.id ?? ""
    check(226, "SSS: a window's name finds its tabs; a tab's own name still wins", Set(byWindow) == ["c:1", "c:2"] && byTab == "c:2", "clients → \(byWindow); shop → \(byTab)")
    SSSIndex.fixture = brandTabs; SSSIndex.shared.refresh()
    let nm = SSSModel(); var given: [String] = []; nm.onName = { i, n in given.append("\(i.window):\(n)") }
    nm.query = "lockup"; let lockupFirst = nm.results.first?.id == "c:4"
    nm.startNaming(); let suggested = nm.query, frozen = nm.results.first?.id == "c:4"
    nm.query = "Brand work"; nm.submit(); let back = nm.query == "lockup" && nm.naming == nil
    nm.startNaming(); nm.query = "never"; nm.escape(); let cancelled = given.count == 1 && nm.naming == nil && nm.query == "lockup"
    check(227, "SSS: ⌘R names the chosen thing's window (Return gives it, Esc backs out)", lockupFirst && suggested == n1 && frozen && back && cancelled && given == ["7:Brand work"],
          "suggested “\(suggested)”; given \(given)")
    // The bar's text keys, on a real text view in a real window (the clipboard is put back afterwards).
    let kw = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 40), styleMask: [.titled], backing: .buffered, defer: true)
    let tv = NSTextView(frame: kw.contentView!.bounds); tv.allowsUndo = true; kw.contentView!.addSubview(tv); kw.makeFirstResponder(tv)
    func key(_ c: String, _ m: NSEvent.ModifierFlags = .command) -> Bool {
        guard let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: m, timestamp: 0, windowNumber: kw.windowNumber, context: nil,
                                       characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: 0) else { return false }
        return SSSField.Keys.edit(e, tv)
    }
    let pb = NSPasteboard.general, saved = pb.string(forType: .string)
    tv.insertText("paradox", replacementRange: NSRange(location: NSNotFound, length: 0)); tv.breakUndoCoalescing()
    let selAll = key("a") && tv.selectedRange() == NSRange(location: 0, length: 7)
    let copied = key("c") && pb.string(forType: .string) == "paradox"
    tv.insertText("brand", replacementRange: tv.selectedRange()); tv.breakUndoCoalescing()
    let undone = key("z") && tv.string != "brand", afterUndo = tv.string, redone = key("Z", [.command, .shift]) && tv.string == "brand"
    let pasted = key("a") && key("v") && tv.string == "paradox"
    let others = !key("r") && !key("a", [.command, .option])
    pb.clearContents(); if let saved { pb.setString(saved, forType: .string) }
    check(228, "SSS: ⌘A, ⌘C, ⌘V, ⌘Z and ⇧⌘Z work in the bar as in any text box", selAll && copied && undone && redone && pasted && others,
          "select \(selAll), copy \(copied), undo \(undone) “\(afterUndo)”, redo \(redone), paste \(pasted), leaves others \(others)")
    SSSIndex.fixture = desk; SSSIndex.shared.refresh()
    // Open Anything (experimental): off by default and then nothing changes; on, closed things join, open ones win ties.
    SSSPlaces.fixtureOn = false; SSSPlaces.fixture = sssPlacesFixture()
    let offM = SSSModel(); offM.query = "calculator"
    let offClean = !offM.results.contains { $0.kind == .place || $0.kind == .web } && UserDefaults.standard.object(forKey: "sssOpenAnything") as? Bool != true
    SSSPlaces.fixtureOn = true
    let onM = SSSModel(); onM.query = "paradox"
    let openWins = onM.results.first?.kind == .tab && onM.results.contains { $0.kind == .place && $0.title.hasPrefix("Paradox") } && onM.results.last?.kind == .web
    onM.query = "calculator"; let calc = onM.results.first
    onM.query = "wifi"; let wifi = onM.results.first
    onM.query = "q3 budget"; let budget = onM.results.first
    onM.query = "oban ferry times"; let web = onM.results.first
    let verbs = SSSPlaces.verb(desk[0]) == "Found" && calc.map(SSSPlaces.verb) == "Open" && web.map(SSSPlaces.verb) == "Open"
    check(229, "SSS: Open Anything is off by default and, off, finds only what's open", offClean, "closed things while off: \(offM.results.filter { $0.kind == .place }.map(\.title))")
    check(230, "SSS: Open Anything: an open thing beats a closed one; an app, a file, a setting, and the web last", openWins
          && calc?.title == "Calculator" && wifi?.url.hasPrefix("x-apple.systempreferences:") == true && budget?.title == "Q3 Budget.numbers"
          && web?.kind == .web && web?.url.contains("q=oban%20ferry%20times") == true && onM.level == 0,
          "paradox → \(onM.results.first?.title ?? "-"); calculator → \(calc?.title ?? "-"); wifi → \(wifi?.title ?? "-"); q3 → \(budget?.title ?? "-"); web → \(web?.url ?? "-")")
    check(231, "SSS: the bar says Found for what's open and Open for what it will open", verbs, "Found/Open: \(verbs)")
    let panesOK = SSSPlaces.settings.count == SSSPlaces.panes.count && SSSPlaces.settings.allSatisfy { URL(string: $0.url) != nil } && FileManager.default.fileExists(atPath: SSSPlaces.settingsPath)
    check(232, "SSS: every System Settings pane it offers has an address macOS can open", panesOK, "\(SSSPlaces.settings.count) panes")
    SSSPlaces.fixtureOn = nil; SSSPlaces.fixture = nil
    let menuMark = SSSGlyph.image()
    check(217, "SSS: its mark draws for the menu", menuMark.isTemplate && menuMark.size.width > menuMark.size.height, "\(Int(menuMark.size.width)) × \(Int(menuMark.size.height))")
    SSSIndex.fixture = nil
    return Int32(failures)
}

/// `Focus --selftest-sss-live`: the real thing, once: reads this Mac, goes to the window used before this one, checks
/// it came forward, and comes straight back. About two seconds; nothing is closed or changed.
func sssLiveTest() -> Int32 {
    _ = NSApplication.shared
    var done = false; SSSIndex.shared.refresh { done = true }
    let until = Date().addingTimeInterval(8); while !done && Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    let all = SSSRank.search("", in: SSSIndex.shared.items)
    let tabs = all.filter { $0.kind == .tab }.count, wins = all.filter { $0.kind == .window }.count
    print("sss-live: accessibility \(SSSIndex.windowsAllowed ? "allowed" : "NOT allowed") · \(wins) windows · \(tabs) tabs · \(all.count - tabs - wins) apps without a window · browsers waiting for permission: \(SSSIndex.shared.tabsWaiting)")
    func frontNow() -> String {
        guard let a = NSWorkspace.shared.frontmostApplication else { return "?" }
        let el = AXUIElementCreateApplication(a.processIdentifier); var v: CFTypeRef?
        var title = ""
        if AXUIElementCopyAttributeValue(el, kAXFocusedWindowAttribute as CFString, &v) == .success, let w = v, CFGetTypeID(w) == AXUIElementGetTypeID() {
            var t: CFTypeRef?; if AXUIElementCopyAttributeValue(w as! AXUIElement, kAXTitleAttribute as CFString, &t) == .success { title = t as? String ?? "" }
        }
        return "\(a.localizedName ?? "?") — \(title)"
    }
    func wait(_ s: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    guard all.count >= 2 else { print("sss-live: FAIL  fewer than two things open"); return 1 }
    let home = all[0], away = CommandLine.arguments.contains("tab") ? (all.first { $0.kind == .tab && $0.order >= 20 } ?? all[1]) : all[1]
    let before = frontNow()
    SSSIndex.shared.open(away); wait(1.4)
    let there = frontNow(), ok = there.hasPrefix(away.app) && (away.kind == .app || there.contains(String(away.title.prefix(12))))   // (a plain title is the start of the full one)
    SSSIndex.shared.open(home); wait(1.4)
    let back = frontNow()
    print("sss-live: \(ok ? "PASS" : "FAIL")  went to [\(away.kind)] \(away.app) — \(away.title.prefix(40)) · in front was: \(there.prefix(70))")
    let returned = back.hasPrefix(home.app) && (home.kind == .app || back.contains(String(home.title.prefix(12))))
    print("sss-live: \(returned ? "PASS" : "FAIL")  came back to \(home.title.prefix(30)) · before: \(before.prefix(60)) · after: \(back.prefix(60))")
    return ok && returned ? 0 : 1
}

/// `Focus --sss-go=WORDS --log FILE`: the real path, once, as Focus itself (launch with `open`, so macOS applies
/// Focus's own permissions): read this Mac, find WORDS, go there, and write what happened to FILE.
func sssGo(_ query: String, log: String) -> Never {
    _ = NSApplication.shared
    var lines: [String] = []
    func say(_ s: String) { lines.append(s); try? lines.joined(separator: "\n").write(toFile: log, atomically: true, encoding: .utf8) }
    say("accessibility \(SSSIndex.windowsAllowed); chrome automation \(SSSIndex.automation("com.google.Chrome", ask: false))")
    var done = false; SSSIndex.shared.refresh { done = true }
    let until = Date().addingTimeInterval(8); while !done && Date() < until { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    let items = SSSIndex.shared.items
    say("read \(items.filter { $0.kind == .tab }.count) tabs, \(items.filter { $0.kind == .window }.count) windows, \(items.filter { $0.kind == .app }.count) apps; waiting \(SSSIndex.shared.tabsWaiting); last script error: \(SSSIndex.lastScriptError.prefix(160))")
    let patient = CommandLine.arguments.contains("--patient")                   // as the background reader does
    var deep = false; SSSIndex.shared.deepen(patient: patient) { deep = true }
    let wait = Date().addingTimeInterval(patient ? 250 : 14); while !deep && Date() < wait { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    let read = SSSIndex.shared.items
    say(SSSIndex.shared.lastRead)
    say("contents: \(read.filter { $0.kind == .tab && !$0.text.isEmpty }.count) of \(read.filter { $0.kind == .tab }.count) tabs read, \(read.filter { $0.kind == .window && !$0.text.isEmpty }.count) windows read, \(read.reduce(0) { $0 + $1.text.count } / 1000) thousand letters; page reading off in: \(SSSIndex.shared.scriptOff)")
    let windows = Dictionary(grouping: read.filter { $0.kind == .tab }, by: { "\($0.bundle):\($0.window)" }).values
    say("window names it would suggest (nothing is named): " + windows.map { w in (w[0].windowName.isEmpty ? "" : "[named “\(w[0].windowName)”] ") + SSSRank.suggestName(w) }.joined(separator: "  //  "))
    let found = SSSRank.search(query, in: read)
    say("“\(query)” → \(found.count) results; top: " + found.prefix(5).map { "[\($0.kind)] \($0.title.prefix(40)) (about \(Int(SSSRank.about([query.lowercased()], query.lowercased(), $0)))) · \($0.host) · w\($0.window) t\($0.tab)" }.joined(separator: " | "))
    if let top = found.first, !CommandLine.arguments.contains("--dry") {
        SSSIndex.lastScriptError = ""
        SSSIndex.shared.open(top); RunLoop.main.run(until: Date().addingTimeInterval(2.0))
        let front = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
        let now = SSSIndex.script("tell application id \"\(top.bundle)\" to return (URL of active tab of front window)") ?? "(could not ask)"
        say("after going: in front is \(front); the browser's front tab is \(now.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)); script error: \(SSSIndex.lastScriptError.prefix(160))")
    }
    exit(0)
}

/// `Focus --sss-page`: the Super Smart Search page on its own in a plain window (test settings, nothing saved), to
/// press real keys in it. Launch with `open` so macOS applies Focus's own permissions.
func sssPageWindow() -> Never {
    let app = NSApplication.shared; app.setActivationPolicy(.accessory)
    let f = Focus(store: UserDefaults(suiteName: "com.labern.focus.selftest")!)
    let m = DesktopModel(f); m.still = true
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 420), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    w.title = "Focus test — closes itself"; w.isReleasedWhenClosed = false
    w.contentView = NSHostingView(rootView: SSSPage(m: m).frame(width: 760, height: 420).background(Site.bg))
    w.center(); w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    DispatchQueue.main.asyncAfter(deadline: .now() + 25) { exit(0) }
    app.run(); exit(0)
}
