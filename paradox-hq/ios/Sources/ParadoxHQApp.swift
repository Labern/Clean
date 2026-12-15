import SwiftUI
import UIKit
import SwiftData
import Combine

@main
struct ParadoxHQApp: App {
    // Made in `init`, after a fresh install has had its settings put back, so
    // each one starts from the restored values.
    @State private var money: MoneyStore
    @State private var lock: AppLock
    @State private var feed: FeedSync
    @State private var site: SiteMonitor
    @State private var backups: Backups
    @State private var vault: Vault
    @State private var shelf: IconShelf
    @State private var profile: Profile
    @State private var work: WorkStore
    @State private var cloud: CloudSync
    @State private var record: RecordStore
    @State private var register: RegisterStore
    @State private var applications: ApplicationStore
    @AppStorage("appearance") private var appearance: Appearance = .dark
    @AppStorage("typeface") private var typeface: Typeface = .system
    @AppStorage(Palette.accentKey) private var accent = 0
    @AppStorage(Palette.secondKey) private var second = 0
    @AppStorage(Palette.buttonsKey) private var colouredButtons = false
    private let container: ModelContainer

    init() {
        // What older builds let the system keep of the server's answers goes before anything is drawn.
        WebCache.wipe()
        Face.load()
        // The system's own spinner on pull to refresh is hidden: the five stars turn in its place.
        UIRefreshControl.appearance().tintColor = .clear
        let container: ModelContainer
        do {
            container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self)
        } catch {
            fatalError("The store couldn't be opened: \(error)")
        }
        // A new install signs in again, whatever the Keychain still holds.
        Entry.arrive()
        self.container = container
        _money = State(initialValue: MoneyStore())
        _lock = State(initialValue: AppLock())
        _feed = State(initialValue: FeedSync())
        _site = State(initialValue: SiteMonitor())
        _backups = State(initialValue: Backups())
        _vault = State(initialValue: Vault())
        _shelf = State(initialValue: IconShelf())
        _profile = State(initialValue: Profile())
        _work = State(initialValue: WorkStore())
        _cloud = State(initialValue: CloudSync())
        _record = State(initialValue: RecordStore())
        _register = State(initialValue: RegisterStore())
        _applications = State(initialValue: ApplicationStore())
        if Launch.unlocked {
            Seed.run(container.mainContext)
            Seed.sampleNotes(container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            dressed(Gate { RootView() })
        }
        .modelContainer(container)
        .commands { DeckCommands(container: container) }
        .backgroundTask(.appRefresh(Background.id)) {
            await Background.run()
        }

        // iPad: a note or a project in a window of its own, behind the same lock.
        WindowGroup(for: Loose.self) { $loose in
            dressed(Gate {
                if let loose { LooseWindow(loose: loose) }
            })
        }
        .modelContainer(container)
        .defaultSize(width: 620, height: 860)
    }

    /// What every window is given.
    private func dressed(_ content: some View) -> some View {
        content
                .environment(money)
                .environment(lock)
                .environment(feed)
                .environment(site)
                .environment(backups)
                .environment(vault)
                .environment(shelf)
                .environment(profile)
                .environment(work)
                .environment(cloud)
                .environment(record)
                .environment(register)
                .environment(applications)
                .preferredColorScheme(appearance.scheme)
                // Text with no font of its own follows the typeface too; a change redraws everything.
                .font(Face.style(.body))
                // The same for the colours chosen in Settings.
                .id("\(typeface.rawValue) \(accent) \(second) \(colouredButtons)")
                .tint(Ink.violet)
    }
}

/// Holds the app behind the sign-in and the lock, and refreshes everything on the way in.
/// Signed out, the content isn't covered: it isn't built at all.
struct Gate<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(AppLock.self) private var lock
    @Environment(MoneyStore.self) private var money
    @Environment(FeedSync.self) private var feed
    @Environment(SiteMonitor.self) private var site
    @Environment(Backups.self) private var backups
    @Environment(Vault.self) private var vault
    @Environment(IconShelf.self) private var shelf
    @Environment(WorkStore.self) private var work
    @Environment(CloudSync.self) private var cloud
    @Environment(RecordStore.self) private var record
    @Environment(RegisterStore.self) private var register
    @Environment(ApplicationStore.self) private var applications
    @Environment(Profile.self) private var profile
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context

    /// What stands in front of the app, if anything.
    private var guardedBy: Shield.Face? {
        if Launch.screen == "lock" { return .locked }
        // The sign-in page itself is covered only once the app is left, for the app switcher's picture.
        guard cloud.inside else { return phase == .background ? .cover : nil }
        if lock.locked { return .locked }
        return phase == .active ? nil : .cover
    }

    var body: some View {
        ZStack {
            if !cloud.inside {
                CloudSignIn(page: true)
                    .transition(.opacity)
            } else if cloud.leaving || Launch.screen == "leaving" {
                LeavingView()
            } else if Launch.screen == "widgets" {
                WidgetGallery()
            } else if Launch.screen == "designer" {
                IconDesigner()
            } else {
                content()
                    .accessibilityHidden(guardedBy != nil)
                // Here too, so not one frame of the app is drawn before the window above is up.
                if guardedBy != nil { LockView(cover: true) }
            }
        }
        .animation(.easeOut(duration: 0.25), value: cloud.inside)
        // In a window above this one, so an open sheet is covered too.
        .background(Shield(face: guardedBy, lock: lock))
        // Anything saved on the phone is sent on a moment later.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in cloud.kick() }
        .onChange(of: cloud.inside) { _, inside in
            guard inside else { return left() }
            Task { await enter() }
        }
        // A sync finished, here or because something changed on another device: these follow it.
        .onChange(of: cloud.last) { _, last in
            guard last != nil, cloud.inside else { return }
            Task {
                await follow()
                // An idea written on another device is here at once, not at the next refresh.
                await register.refresh(cloud: cloud, force: true)
            }
        }
        // The last reading only: asking the server to read again would change it again.
        .onChange(of: cloud.readings) {
            guard cloud.inside else { return }
            Task { await record.refresh(cloud: cloud) }
        }
        .task {
            // Face ID can only be asked for while the app is in front; before that
            // it fails and would show "Try again" instead of the prompt.
            if phase == .active, cloud.inside { await lock.unlock() }
        }
        .task {
            // An icon made in the designer goes on the first time a build carrying it opens.
            // iOS refuses an icon change until the app is active; if it isn't yet, the
            // change below puts it on the moment it is.
            if phase == .active { shelf.adopt() }
            // An older build may have left figures and reminders behind without a sign-in.
            guard cloud.inside else { return left() }
            await enter()
        }
        .onChange(of: phase) { _, new in
            // Closing one of several windows isn't leaving the app.
            if new == .background, Windows.anyInFront { return }
            guard cloud.inside else {
                // A sign-out that couldn't be finished is tried again.
                if new == .active { left() }
                return
            }
            lock.changed(to: new)
            if new == .background {
                cloud.pause()
                Background.schedule()
                // Every time you leave the app, a copy is kept on the phone and in the
                // Keychain, and another goes to the backup folder.
                try? context.save()
                vault.save(context)
                backups.write(context)
                shelf.mirror(into: backups)
                // Ticks made since the last refresh change what the widgets show.
                Task { await Bridge.publish(money: money, site: site, context: context) }
            }
            guard new == .active else { return }
            shelf.adopt()
            cloud.start(context, profile: profile)
            Task {
                // After a refusal the lock waits for a tap, so cancelling
                // Face ID doesn't bring the prompt straight back.
                if !lock.refused { await lock.unlock() }
                await refresh()
            }
        }
    }

    private var departure: Departure {
        Departure(context: context, cloud: cloud, vault: vault, register: register, applications: applications,
                  record: record, work: work, money: money, profile: profile)
    }

    /// Signed out: the work comes off the device, the widgets go blank.
    private func left() {
        Bridge.clear()
        Task {
            // The app's own pages are gone from the window before what they show is removed.
            try? await Task.sleep(for: .seconds(0.5))
            guard !cloud.inside else { return }
            departure.leave()
        }
    }

    /// Signed in: the store is made ready, and everything is read.
    private func enter() async {
        if !Launch.unlocked {
            // What was kept at the last sign-out, if there was one; a new install finds the Keychain's copy instead.
            if !departure.arrive() { Vault.recoverIfFresh(context) }
            vault.reread()
            Seed.ready(context)
        }
        cloud.start(context, profile: profile)
        await refresh()
    }

    private func refresh() async {
        guard cloud.inside else { return }
        await money.refresh(cloud: cloud)
        await feed.pull(into: context)
        await site.check()
        await Bridge.publish(money: money, site: site, context: context)
        await work.refresh(cloud: cloud)
        // Nothing kept yet: ask the server to read it now, rather than wait for the command centre to be opened.
        if record.projects.isEmpty { await record.open(cloud: cloud) } else { await record.refresh(cloud: cloud) }
        await register.refresh(cloud: cloud)
        await follow()
    }

    /// What is read straight from the server rather than kept in the phone's own store.
    private func follow() async {
        await applications.refresh(cloud: cloud)
        await WorkChoice.pull(cloud: cloud)
    }
}

enum Screen: String, Hashable {
    case today, projects, notes, money, company
    /// iPad only: the Projects pane, the command centre and Agents as sections of their own.
    case board, centre, agents
}

struct RootView: View {
    @State private var deck = Deck(RootView.opening())
    /// The section each iPad window was left on, put back when it returns.
    @SceneStorage("section") private var section = ""
    @Environment(\.horizontalSizeClass) private var size
    @Environment(AppLock.self) private var lock
    @Environment(MoneyStore.self) private var money
    @Environment(FeedSync.self) private var feed
    @Environment(SiteMonitor.self) private var site
    @Environment(WorkStore.self) private var work
    @Environment(RecordStore.self) private var record
    @Environment(RegisterStore.self) private var register
    @Environment(CloudSync.self) private var cloud
    @Environment(\.modelContext) private var context

    /// An iPad with room (full screen, or the larger side of Split View). A narrow iPad window
    /// is laid out exactly like the phone.
    private var wide: Bool { size == .regular }

    private var tabs: some View {
        TabView(selection: $deck.screen) {
            // The front page. It was "Today"; the tab's value keeps that name for launch arguments.
            Tab("Work", systemImage: "star.fill", value: Screen.today) {
                TodayView()
            }
            Tab("To-do", systemImage: "checklist", value: Screen.projects) {
                ProjectsView()
            }
            Tab("Notes", systemImage: "note.text", value: Screen.notes) {
                NotesView()
            }
            Tab("Money", systemImage: "chart.bar.fill", value: Screen.money) {
                MoneyView()
            }
            Tab("Company", systemImage: "building.columns.fill", value: Screen.company) {
                CompanyView()
            }
        }
    }

    var body: some View {
        Group {
            if wide { Stage(deck: deck) } else { tabs }
        }
        .scrollDismissesKeyboard(.interactively)
        .environment(deck)
        // The menu bar acts on the window in front, and on nothing while the app is locked.
        .focusedSceneValue(lock.locked ? nil : deck)
        .onAppear {
            if wide, Launch.screen.isEmpty, let last = Screen(rawValue: section) { deck.screen = last }
            fit()
        }
        .onChange(of: wide) { fit() }
        .onChange(of: deck.screen) { _, new in
            section = new.rawValue
            fit()
        }
        .onChange(of: deck.refreshes) {
            deck.working = true
            Task {
                await money.refresh(cloud: cloud)
                await feed.pull(into: context)
                await site.check()
                await work.refresh(force: true, cloud: cloud)
                await record.refresh(cloud: cloud, fresh: true)
                await register.refresh(cloud: cloud, force: true)
                deck.working = false
                deck.refreshed += 1
                Thud.success()
            }
        }
        .task {
            // Asked once the window is on screen; asked earlier, the turn is ignored.
            try? await Task.sleep(for: .seconds(1))
            Wide.landscapeForScreenshots()
        }
    }
}

extension RootView {
    /// A phone's width has no section for these: the command centre and Agents are in Company, Projects in To-do.
    private func fit() {
        guard !wide else { return }
        if deck.screen == .centre || deck.screen == .agents { deck.screen = .company }
        if deck.screen == .board { deck.screen = .projects }
    }

    /// The tab to open on, which a launch argument can choose.
    static func opening() -> Screen {
        switch Launch.screen {
        case "project", "cards": .projects
        case "note": .notes
        case "board", "board-project": .board
        case "centre", "centre-project", "centre-line", "centre-projects": .centre
        case "account": .company
        case let name where name.hasPrefix("agents"): .agents
        default: Screen(rawValue: Launch.screen) ?? .today
        }
    }
}

/// The widgets drawn at their real sizes, so the cloud build can photograph them.
/// Reached only with the launch argument `-screen widgets`.
struct WidgetGallery: View {
    var body: some View {
        let snapshot = WidgetSnapshot.sample
        ScrollView {
            VStack(spacing: 22) {
                WidgetSmall(snapshot: snapshot)
                    .padding(16)
                    .frame(width: 170, height: 170)
                    .background(.black, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                WidgetMedium(snapshot: snapshot)
                    .padding(16)
                    .frame(width: 364, height: 170)
                    .background(.black, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                HStack(spacing: 16) {
                    WidgetLockRect(snapshot: snapshot)
                        .padding(8)
                        .frame(width: 172, height: 76)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    WidgetLockCircle(snapshot: snapshot)
                        .frame(width: 76, height: 76)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .foregroundStyle(.white)
            }
            .padding(.top, 70)
            .frame(maxWidth: .infinity)
        }
        .background(Color(hex: 0x2B2440))
    }
}
