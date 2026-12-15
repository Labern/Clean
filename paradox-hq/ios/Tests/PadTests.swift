import Testing
import Foundation
import SwiftData
import SwiftUI
import UIKit
@testable import ParadoxHQ

@Suite("iPad columns")
struct ColumnTests {
    @Test func asManyColumnsAsFit() {
        #expect(Columns.count(width: 340, spacing: 18) == 1)
        #expect(Columns.count(width: 712, spacing: 18) == 2)   // iPad mini, upright
        #expect(Columns.count(width: 1344, spacing: 18) == 3)  // 13-inch on its side, sidebar hidden
        #expect(Columns.count(width: 5000, spacing: 18) == Columns.most)
        #expect(Columns.count(width: 0, spacing: 18) == 1)
        #expect(Columns.count(width: .infinity, spacing: 18) == 1)
    }

    @Test func eachCardGoesToTheShortestColumn() {
        #expect(Columns.place([100, 300, 50, 50], in: 2, spacing: 10) == [0, 1, 0, 0])
    }

    @Test func aWideCardTakesTwoColumns() {
        #expect(Columns.place([200, 50, 50, 80], spans: [2, 1, 1, 1], in: 3, spacing: 10) == [0, 2, 2, 2])
        #expect(Columns.tops([200, 50, 50], [0, 2, 2], spans: [2], in: 3, spacing: 10).tops == [0, 0, 60])
        // One column: a wide card is an ordinary one.
        #expect(Columns.place([200, 50], spans: [2, 1], in: 1, spacing: 10) == [0, 0])
        #expect(Columns.height([200, 50], [0, 0], spans: [2, 1], in: 1, spacing: 10) == 260)
    }

    @Test func anEmptyCardTakesNoRoom() {
        #expect(Columns.place([0, 100, 100], in: 2, spacing: 10) == [0, 0, 1])
        #expect(Columns.height([0, 100], [0, 0], in: 1, spacing: 10) == 100)
    }

    @Test func aCardStaysPutUntilThePageIsLopsided() {
        // A little growth leaves the cards where they are.
        #expect(Columns.settle([120, 100, 100], kept: [0, 1, 0], in: 2, spacing: 10) == [0, 1, 0])
        // Far too long on one side deals them again.
        #expect(Columns.settle([900, 100, 500], kept: [0, 1, 0], in: 2, spacing: 10) == [0, 1, 1])
        // Fewer columns than before: the old places mean nothing.
        #expect(Columns.settle([100, 100], kept: [0, 2], in: 2, spacing: 10) == [0, 1])
    }
}

@Suite("One window's state") @MainActor
struct DeckTests {
    @Test func findGoesSomewhereThatCanBeSearched() {
        let deck = Deck(.money)
        deck.find()
        #expect(deck.screen == .notes && deck.finding)
        let centre = Deck(.centre)
        centre.find()
        #expect(centre.screen == .centre && centre.finding)
    }

    @Test func aNewNoteOpensInNotes() throws {
        let container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let deck = Deck(.today)
        deck.write(in: container.mainContext)
        #expect(deck.screen == .notes)
        #expect(deck.note?.text == "")
    }

    @Test func everySectionHasItsOwnKey() {
        #expect(Set(DeckCommands.places.map { String($0.key.character) }).count == DeckCommands.places.count)
        #expect(Set(DeckCommands.places.map(\.screen)).count == 8)
    }

    @Test func anOlderWidgetSnapshotStillOpens() throws {
        var fields = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(WidgetSnapshot.sample)) as? [String: Any])
        fields["lines"] = nil
        let old = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(old.lines == nil && old.month == WidgetSnapshot.sample.month)
    }
}

/// Draws every iPad section at every iPad's size into a folder, to be looked at. Runs only when asked:
/// `TEST_RUNNER_RENDER_DIR=/some/folder xcodebuild test -only-testing:ParadoxHQTests/PadRenders …`
@Suite("iPad renders", .serialized, .enabled(if: ProcessInfo.processInfo.environment["RENDER_DIR"] != nil)) @MainActor
struct PadRenders {
    static let sizes: [(name: String, size: CGSize, wide: Bool)] = [
        ("13-side", CGSize(width: 1376, height: 1032), true),
        ("13-up", CGSize(width: 1032, height: 1376), true),
        // The M1 iPads: Air 10.9-inch, Pro 11-inch, Pro 12.9-inch.
        ("m1-air-side", CGSize(width: 1180, height: 820), true),
        ("m1-air-up", CGSize(width: 820, height: 1180), true),
        ("m1-pro11-side", CGSize(width: 1194, height: 834), true),
        ("m1-pro11-up", CGSize(width: 834, height: 1194), true),
        ("m1-pro13-side", CGSize(width: 1366, height: 1024), true),
        ("m1-pro13-up", CGSize(width: 1024, height: 1366), true),
        ("mini-up", CGSize(width: 744, height: 1133), true),
        ("split", CGSize(width: 375, height: 1032), false),
    ]

    @Test func everySection() async throws {
        let folder = URL(filePath: try #require(ProcessInfo.processInfo.environment["RENDER_DIR"]))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        UserDefaults.standard.register(defaults: ["unlocked": true, "sampleNotes": true])
        // The other tests run in this same app, and expect it as it ships.
        defer { UserDefaults.standard.register(defaults: ["unlocked": false, "sampleNotes": false, "screen": ""]) }
        for (name, size, view) in [("widget-large", CGSize(width: 364, height: 382), AnyView(WidgetLarge(snapshot: .sample))),
                                   ("widget-extra-large", CGSize(width: 795, height: 378), AnyView(WidgetExtraLarge(snapshot: .sample)))] {
            let drawn = ImageRenderer(content: view.padding(16).frame(width: size.width, height: size.height).background(.black))
            try #require(drawn.uiImage?.pngData()).write(to: folder.appending(path: "\(name).png"))
        }
        let container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        Seed.run(container.mainContext)
        Seed.sampleNotes(container.mainContext)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let only = ProcessInfo.processInfo.environment["RENDER_ONLY"]
        for shape in Self.sizes {
            // "centre-project" is the command centre with a project open.
            for screen in [Screen.today, .projects, .board, .notes, .money, .company, .centre].map(\.rawValue) + ["centre-project", "centre-projects", "board-project", "note", "agents-now", "agents-activity", "agents-messages", "agents-handovers", "agents-access"] {
                if !shape.wide, screen.hasPrefix("board") || screen.hasPrefix("centre") { continue }
                let name = "\(shape.name)-\(screen)"
                if let only, !name.contains(only) { continue }
                UserDefaults.standard.register(defaults: ["screen": screen])
                let view = RootView()
                    .environment(MoneyStore(demo: true)).environment(AppLock()).environment(FeedSync()).environment(SiteMonitor())
                    .environment(Backups()).environment(Vault()).environment(IconShelf()).environment(Profile())
                    .environment(WorkStore()).environment(CloudSync()).environment(RecordStore()).environment(RegisterStore()).environment(ApplicationStore())
                    .modelContainer(container)
                    .preferredColorScheme(ProcessInfo.processInfo.environment["RENDER_LIGHT"] == nil ? .dark : .light)
                    .font(Face.style(.body))
                    .tint(Ink.violet)
                let host = UIHostingController(rootView: view)
                host.traitOverrides.horizontalSizeClass = shape.wide ? .regular : .compact
                let window = UIWindow(windowScene: scene)
                window.frame = CGRect(origin: .zero, size: shape.size)
                window.rootViewController = host
                window.isHidden = false
                try await Task.sleep(for: .seconds(2.5))
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let picture = UIGraphicsImageRenderer(size: shape.size, format: format).image { _ in
                    window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
                try #require(picture.pngData()).write(to: folder.appending(path: "\(name).png"))
                window.isHidden = true
                window.rootViewController = nil
            }
        }
    }
}
