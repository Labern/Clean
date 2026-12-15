// Claude New Window: a personal, invisible helper that gives the Claude
// desktop app a ⇧⌘N "New Session in New Window" shortcut.
//
// Claude's own web UI binds ⇧⌘N to "New incognito chat" and sees the key
// before its menu bar does, so a per-app menu shortcut alone is not enough.
// This helper registers a Carbon hotkey for ⇧⌘N ONLY while Claude is the
// frontmost app (every other app keeps its own ⇧⌘N), and on a press it
// clicks File → "New Session in New Window" through the Accessibility API,
// then places the new window where the user last left one.
//
// Ported from the Usage app (ClaudeUsageMonitor, commit ec2ed17).

import AppKit
import ApplicationServices
import Carbon.HIToolbox

// MARK: - The Claude side

enum ClaudeNewWindow {
    static let claudeBundleID = "com.anthropic.claudefordesktop"
    static let menuTitle = "New Session in New Window"
    static let keyEquivalent = "@$n" // ⌘ + ⇧ + N
    private static let prefsKey = "NSUserKeyEquivalents" as CFString
    private static let frameDefaultsKey = "newClaudeWindowFrame"

    /// Writes ⇧⌘N as the menu item's per-app shortcut in Claude's own
    /// preferences, so it shows next to the item. Claude reads it at launch.
    static func installMenuShortcut() {
        let domain = claudeBundleID as CFString
        var shortcuts = (CFPreferencesCopyAppValue(prefsKey, domain) as? [String: String]) ?? [:]
        guard shortcuts[menuTitle] != keyEquivalent else { return }
        shortcuts[menuTitle] = keyEquivalent
        CFPreferencesSetAppValue(prefsKey, shortcuts as CFDictionary, domain)
        CFPreferencesAppSynchronize(domain)
    }

    /// Asks macOS at most once per run, so the system dialog never repeats.
    private static var askedThisRun = false

    @discardableResult
    static func hasAccessibility(prompt: Bool) -> Bool {
        let ask = prompt && !askedThisRun
        if ask { askedThisRun = true }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: ask] as CFDictionary)
    }

    static var runningClaude: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: claudeBundleID).first
    }

    /// Presses Claude's "New Session in New Window" menu item directly.
    @discardableResult
    static func pressMenuItem() -> Bool {
        guard hasAccessibility(prompt: true), let claude = runningClaude else { return false }
        let app = AXUIElementCreateApplication(claude.processIdentifier)
        guard let menuBar = axValue(app, kAXMenuBarAttribute) else { return false }
        // Walk every top-level menu rather than assuming "File".
        for barItem in axChildren(menuBar as! AXUIElement) {
            for menu in axChildren(barItem) {
                for item in axChildren(menu) where (axValue(item, kAXTitleAttribute) as? String) == menuTitle {
                    return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
                }
            }
        }
        return false
    }

    // MARK: Placing the new window

    private static let cascadeStep: CGFloat = 30
    /// Windows this run has placed, with the frame each was given. If one has
    /// moved since, the user moved it, and that becomes the remembered spot.
    private static var placed: [(window: AXUIElement, frame: CGRect)] = []

    /// All frames are in Accessibility coordinates: origin top-left of the
    /// primary screen, y down.
    static func openNewWindow() {
        noteUserMoves()
        guard let claude = runningClaude else { return }
        let app = AXUIElementCreateApplication(claude.processIdentifier)
        let before = windows(of: app)
        guard pressMenuItem() else { return }
        waitForNewWindow(app: app, before: before, triesLeft: 40)
    }

    private static func waitForNewWindow(app: AXUIElement, before: [AXUIElement], triesLeft: Int) {
        let now = windows(of: app)
        if let new = now.first(where: { w in !before.contains(where: { CFEqual($0, w) }) }) {
            place(new, among: before)
            return
        }
        guard triesLeft > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            waitForNewWindow(app: app, before: before, triesLeft: triesLeft - 1)
        }
    }

    private static var savedFrame: CGRect? {
        get {
            guard let s = UserDefaults.standard.array(forKey: frameDefaultsKey) as? [Double], s.count == 4 else { return nil }
            return CGRect(x: s[0], y: s[1], width: s[2], height: s[3])
        }
        set {
            if let f = newValue {
                UserDefaults.standard.set([f.minX, f.minY, f.width, f.height].map { Double($0) }, forKey: frameDefaultsKey)
            } else {
                UserDefaults.standard.removeObject(forKey: frameDefaultsKey)
            }
        }
    }

    private static func place(_ window: AXUIElement, among others: [AXUIElement]) {
        let screen = screenBounds(containing: others.compactMap(frame(of:)).first?.origin)
        let base: CGRect
        if let s = savedFrame, screen.intersects(s) {
            base = s
        } else {
            // First time (or the saved spot is on a screen that's gone): right half.
            base = CGRect(x: screen.midX, y: screen.minY, width: screen.width / 2, height: screen.height)
        }
        // First free step: no other Claude window already has its corner there.
        let taken = others.compactMap(frame(of:)).map(\.origin)
        var k = 0
        while k < 12, taken.contains(where: { abs($0.x - (base.minX + CGFloat(k) * cascadeStep)) < 8
                                              && abs($0.y - (base.minY + CGFloat(k) * cascadeStep)) < 8 }) {
            k += 1
        }
        let shift = CGFloat(k) * cascadeStep
        var target = base.offsetBy(dx: shift, dy: shift)
        target.size.width = max(360, min(target.width, screen.maxX - target.minX))
        target.size.height = max(300, min(target.height, screen.maxY - target.minY))

        setFrame(target, of: window)
        // The window can still be settling as it opens; set it once more.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            setFrame(target, of: window)
            placed.append((window, frame(of: window) ?? target))
        }
    }

    /// If a window this helper placed has been moved or resized, remember it.
    static func noteUserMoves() {
        guard !placed.isEmpty else { return }
        var moved: CGRect?
        placed = placed.compactMap { entry in
            guard let current = frame(of: entry.window) else { return nil } // closed
            if abs(current.minX - entry.frame.minX) > 4 || abs(current.minY - entry.frame.minY) > 4
                || abs(current.width - entry.frame.width) > 4 || abs(current.height - entry.frame.height) > 4 {
                moved = current
                return (entry.window, current)
            }
            return entry
        }
        if let m = moved { savedFrame = m }
    }

    private static func windows(of app: AXUIElement) -> [AXUIElement] {
        (axValue(app, kAXWindowsAttribute) as? [AXUIElement]) ?? []
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        guard let p = axValue(window, kAXPositionAttribute), let s = axValue(window, kAXSizeAttribute) else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &point)
        AXValueGetValue(s as! AXValue, .cgSize, &size)
        return CGRect(origin: point, size: size)
    }

    private static func setFrame(_ frame: CGRect, of window: AXUIElement) {
        var point = frame.origin, size = frame.size
        guard let p = AXValueCreate(.cgPoint, &point), let s = AXValueCreate(.cgSize, &size) else { return }
        // Position, size, position: a resize near a screen edge can nudge it.
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s)
        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
    }

    /// Usable area of the screen holding `point`, in Accessibility coordinates.
    private static func screenBounds(containing point: CGPoint?) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let flipped = NSScreen.screens.map { s -> CGRect in
            let v = s.visibleFrame
            return CGRect(x: v.minX, y: primaryHeight - v.maxY, width: v.width, height: v.height)
        }
        if let point = point, let hit = flipped.first(where: { $0.insetBy(dx: -1, dy: -40).contains(point) }) { return hit }
        return flipped.first ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private static func axValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private static func axChildren(_ element: AXUIElement) -> [AXUIElement] {
        (axValue(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
    }
}

// MARK: - The hotkey

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var handlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    private var frontAppObserver: NSObjectProtocol?
    private static let signature: OSType = 0x434E5748 // 'CNWH'
    private static let hotKeyID: UInt32 = 1

    func applicationDidFinishLaunching(_ notification: Notification) {
        ClaudeNewWindow.installMenuShortcut()
        installHandler()
        frontAppObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncHotKey() }
        }
        syncHotKey()
    }

    private func installHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                var id = EventHotKeyID()
                GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id
                )
                if id.signature == AppDelegate.signature, id.id == AppDelegate.hotKeyID {
                    DispatchQueue.main.async { ClaudeNewWindow.openNewWindow() }
                }
                return noErr
            },
            1, &spec, nil, &handlerRef
        )
    }

    /// ⇧⌘N belongs to this helper only while Claude is frontmost, so every
    /// other app keeps its own ⇧⌘N. A registered hotkey is taken before the
    /// frontmost app sees the key, which stops Claude's "New incognito chat".
    private func syncHotKey() {
        ClaudeNewWindow.noteUserMoves()
        let claudeIsFront = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == ClaudeNewWindow.claudeBundleID
        if claudeIsFront, hotKeyRef == nil {
            RegisterEventHotKey(
                UInt32(kVK_ANSI_N), UInt32(cmdKey | shiftKey),
                EventHotKeyID(signature: Self.signature, id: Self.hotKeyID),
                GetApplicationEventTarget(), 0, &hotKeyRef
            )
        } else if !claudeIsFront, let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
