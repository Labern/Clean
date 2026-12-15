import SwiftUI
import LocalAuthentication
import Observation

/// Face ID (or the passcode) stands between the Home Screen and the figures.
/// It asks only when the app has been out of use for a while (an hour unless
/// changed in Company), not every time it's opened.
@Observable final class AppLock {
    /// The choices for how long the app can be away before it asks again.
    static let choices: [(title: String, seconds: TimeInterval)] = [
        ("1 minute", 60), ("15 minutes", 900), ("1 hour", 3600), ("4 hours", 14_400), ("1 day", 86_400),
    ]

    static var away: TimeInterval {
        get { UserDefaults.standard.object(forKey: "lock-after") as? Double ?? 3600 }
        set { UserDefaults.standard.set(newValue, forKey: "lock-after") }
    }

    /// The last moment the app was open and unlocked. Kept across launches, so
    /// closing and reopening the app soon after doesn't ask again.
    static var lastSeen: Date? {
        get { UserDefaults.standard.object(forKey: "lock-last-seen") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "lock-last-seen") }
    }

    /// True when it has been long enough since the app was last open to ask again.
    nonisolated static func due(lastSeen: Date?, now: Date, after: TimeInterval) -> Bool {
        guard let lastSeen else { return true }
        return now.timeIntervalSince(lastSeen) > after
    }

    var locked: Bool
    var asking = false
    var refused = false
    private var leftAt: Date? = nil

    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "lock") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "lock") }
    }

    init() {
        locked = Self.enabled && !Launch.unlocked && Self.due(lastSeen: Self.lastSeen, now: .now, after: Self.away)
    }

    /// The symbol for whatever this phone unlocks with.
    var symbol: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        switch context.biometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        default: return "lock"
        }
    }

    func lock() {
        guard Self.enabled else { return }
        locked = true
        refused = false
    }

    func unlock() async {
        guard locked, !asking else { return }
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            // No Face ID and no passcode on this device (a fresh Simulator):
            // there is nothing to check against.
            locked = false
            return
        }
        asking = true
        let passed: Bool = await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open PARADOX") { @Sendable success, _ in
                continuation.resume(returning: success)
            }
        }
        asking = false
        locked = !passed
        refused = !passed
        if passed { Self.lastSeen = .now }
    }

    /// Just signed in with the password: not asked for Face ID on top of it.
    func arrived() {
        locked = false
        refused = false
        Self.lastSeen = .now
    }

    /// Asks for Face ID or the passcode. A device with neither can't say whose hands it is in, so the answer is no.
    static func confirm(_ reason: String) async -> Bool {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return false }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { @Sendable success, _ in
                continuation.resume(returning: success)
            }
        }
    }

    func changed(to phase: ScenePhase) {
        switch phase {
        case .background:
            if leftAt == nil { leftAt = .now }
            if !locked { Self.lastSeen = .now }
        case .active:
            if let leftAt, Self.due(lastSeen: leftAt, now: .now, after: Self.away) { lock() }
            leftAt = nil
        default:
            break
        }
    }
}

/// The mark on black. Shown while locked, and over the app in the switcher
/// so the figures never appear in a screenshot of recent apps.
struct LockView: View {
    @Environment(AppLock.self) private var lock
    @State private var arrived = false
    var cover = false

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            VStack(spacing: 44) {
                MarkView(width: 230)
                    .opacity(arrived ? 1 : 0)
                    .offset(y: arrived ? 0 : 8)
                if !cover {
                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: lock.symbol)
                                .font(Face.at(44, .light))
                            if lock.refused {
                                Text("Try again")
                                    .font(Face.style(.footnote, .semibold))
                            }
                        }
                        .foregroundStyle(Ink.violet)
                        .frame(minWidth: 88, minHeight: 88)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Unlock")
                    .keyboardShortcut(.defaultAction)
                    .opacity(lock.asking ? 0.35 : 1)
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) { arrived = true }
        }
    }
}

/// The lock, or the plain mark, in a window above everything else in this scene: a sheet that was
/// left open is behind it too, and so is what the app switcher photographs.
struct Shield: UIViewRepresentable {
    enum Face: Equatable { case locked, cover }
    let face: Face?
    let lock: AppLock

    func makeUIView(context: Context) -> Holder { Holder() }
    func updateUIView(_ view: Holder, context: Context) { view.show(face, lock: lock) }
    static func dismantleUIView(_ view: Holder, coordinator: ()) { view.drop() }

    final class Holder: UIView {
        private var shield: UIWindow? = nil
        private var face: Face? = nil
        private var lock: AppLock? = nil

        func show(_ face: Face?, lock: AppLock) {
            self.lock = lock
            guard face != self.face || (face != nil && shield == nil) else { return }
            self.face = face
            put()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { put() }
        }

        private func put() {
            guard let face, let lock else { return drop() }
            guard let scene = window?.windowScene else { return }
            let shield = self.shield ?? UIWindow(windowScene: scene)
            shield.windowLevel = .alert + 1
            shield.overrideUserInterfaceStyle = window?.traitCollection.userInterfaceStyle ?? .unspecified
            shield.rootViewController = UIHostingController(rootView: LockView(cover: face == .cover).environment(lock))
            self.shield = shield
            // Locked, it takes the keyboard as well, so nothing can be typed into what is behind it.
            if face == .locked { shield.makeKeyAndVisible() } else { shield.isHidden = false }
        }

        func drop() {
            guard let shield else { return }
            let wasKey = shield.isKeyWindow
            shield.isHidden = true
            self.shield = nil
            if wasKey { window?.makeKey() }
        }
    }
}
