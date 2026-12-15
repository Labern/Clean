import Testing
import SwiftUI
import SwiftData
import WidgetKit
@testable import ParadoxHQ

/// "NOTHING is to be shown before the login screen. EVER." (Londaro, 2026-12-15)
@MainActor @Suite(.serialized)
struct EntryTests {
    /// Notes whether it was ever built.
    final class Built { var times = 0 }
    struct Probe: View {
        let built: Built
        var body: some View {
            built.times += 1
            return Text("THE COMPANY'S WORK")
        }
    }

    static let dummy = CloudConfig(url: URL(string: "https://cloud.invalid")!, key: "none")

    func sync(_ config: CloudConfig?) -> CloudSync {
        CloudSync(config: config, file: URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json"))
    }

    /// A window as the app makes one, with this sync in it.
    func open(_ cloud: CloudSync, built: Built, size: CGSize = CGSize(width: 1366, height: 1024),
              picture: String? = nil) async throws {
        let container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let view = Gate { Probe(built: built) }
            .environment(MoneyStore()).environment(AppLock()).environment(FeedSync()).environment(SiteMonitor())
            .environment(Backups()).environment(Vault(folder: URL.temporaryDirectory.appending(path: UUID().uuidString), usesKeychain: false))
            .environment(IconShelf()).environment(Profile()).environment(WorkStore()).environment(cloud)
            .environment(RecordStore()).environment(RegisterStore()).environment(ApplicationStore())
            .modelContainer(container)
            .preferredColorScheme(.dark)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        try await Task.sleep(for: .seconds(1.5))
        if let picture, let folder = ProcessInfo.processInfo.environment["RENDER_DIR"] {
            let drawn = UIGraphicsImageRenderer(size: size).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            try FileManager.default.createDirectory(at: URL(filePath: folder), withIntermediateDirectories: true)
            try drawn.pngData()?.write(to: URL(filePath: folder).appending(path: picture))
        }
        window.isHidden = true
        window.rootViewController = nil
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Project>()) == 0)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Note>()) == 0)
    }

    @Test func signedOutBuildsNothing() async throws {
        let built = Built()
        let cloud = sync(Self.dummy)
        #expect(!cloud.signedIn && !cloud.inside)
        try await open(cloud, built: built, picture: "signed-out.png")
        try await open(cloud, built: built, size: CGSize(width: 402, height: 874), picture: "signed-out-phone.png")
        #expect(built.times == 0)
    }

    struct Sheeted: View {
        @State private var open = true
        var body: some View { Text("behind").sheet(isPresented: $open) { Text("AN OPEN SHEET") } }
    }

    /// Signed out while in use (by hand, or because the server ended it): an open sheet goes with the page.
    @Test func signingOutClosesWhatWasOpen() async throws {
        UserDefaults.standard.register(defaults: ["lock": false])
        defer { UserDefaults.standard.register(defaults: ["lock": true]) }
        let cloud = CloudSync(config: Self.dummy, file: URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), signedIn: true)
        #expect(cloud.inside)
        let container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let view = Gate { Sheeted() }
            .environment(MoneyStore()).environment(AppLock()).environment(FeedSync()).environment(SiteMonitor())
            .environment(Backups()).environment(Vault(folder: URL.temporaryDirectory.appending(path: UUID().uuidString), usesKeychain: false))
            .environment(IconShelf()).environment(Profile()).environment(WorkStore()).environment(cloud)
            .environment(RecordStore()).environment(RegisterStore()).environment(ApplicationStore())
            .modelContainer(container)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: view)
        window.rootViewController = host
        window.makeKeyAndVisible()
        // The server's refusal can end the sign-in by itself within the second, so the sheet is looked for at once.
        var seen = false
        for _ in 0..<60 where !seen {
            seen = host.presentedViewController != nil
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(seen)
        await cloud.signOut()
        try await Task.sleep(for: .seconds(2))
        #expect(!cloud.inside)
        #expect(host.presentedViewController == nil)
        window.isHidden = true
        window.rootViewController = nil
    }

    /// A build with no cloud address has no way to sign in. It stays shut rather than open.
    @Test func aBuildWithNoCloudFailsClosed() async throws {
        let built = Built()
        let cloud = sync(nil)
        #expect(!cloud.inside)
        try await open(cloud, built: built)
        #expect(built.times == 0)
    }

    /// The gate does open: otherwise the tests above would pass with a gate that shows nothing to anyone.
    @Test func theGateOpensForTheScreenshots() async throws {
        UserDefaults.standard.register(defaults: ["unlocked": true])
        defer { UserDefaults.standard.register(defaults: ["unlocked": false]) }
        let built = Built()
        try await open(sync(Self.dummy), built: built)
        #expect(built.times > 0)
    }

    @Test func aNewInstallDropsTheOldSignInAndAnUpdateKeepsIt() throws {
        let fresh = try #require(UserDefaults(suiteName: "entry-fresh")), old = try #require(UserDefaults(suiteName: "entry-old"))
        defer { fresh.removePersistentDomain(forName: "entry-fresh"); old.removePersistentDomain(forName: "entry-old") }
        var dropped = 0
        Entry.arrive(fresh) { dropped += 1 }
        #expect(dropped == 1)
        Entry.arrive(fresh) { dropped += 1 }
        #expect(dropped == 1)
        old.set(true, forKey: "starter-1")
        Entry.arrive(old) { dropped += 1 }
        #expect(dropped == 1)
    }

    @Test func anotherAccountIsTurnedAway() {
        #expect(Entry.admits("a", owner: nil) && Entry.admits("a", owner: "a"))
        #expect(!Entry.admits("b", owner: "a") && !Entry.admits("", owner: nil))
        #expect(Entry.admits("new", email: "me@example.com", owner: "old|me@example.com"))
        #expect(!Entry.admits("new", email: "you@example.com", owner: "old|me@example.com"))
        #expect(!Entry.admits("new", email: "", owner: "old|"))
    }

    @Test func widgetsHaveNothingOnceCleared() {
        WidgetSnapshot.sample.save()
        UserDefaults(suiteName: WidgetSnapshot.group)?.set(Data("old".utf8), forKey: WidgetSnapshot.oldKey)
        WidgetSnapshot.clear()
        #expect(WidgetSnapshot.load() == nil)
        #expect(UserDefaults(suiteName: WidgetSnapshot.group)?.data(forKey: WidgetSnapshot.oldKey) == nil)
    }

    @Test func widgetsAreNotFilledWhileSignedOut() async throws {
        let container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        Seed.run(container.mainContext)
        WidgetSnapshot.clear()
        await Bridge.publish(money: MoneyStore(), site: SiteMonitor(), context: container.mainContext)
        #expect(WidgetSnapshot.load() == nil)
        await Background.run()
        #expect(WidgetSnapshot.load() == nil)
    }

    /// The words that used to be carried in the app stay out of it.
    @Test func nothingPersonalIsCarriedInTheApp() throws {
        let feed = try #require(Feed.bundled())
        #expect(feed.projects.allSatisfy { $0.name.hasPrefix("Example") && ($0.items ?? []).allSatisfy { !$0.title.contains("Stripe") } })
    }
}
