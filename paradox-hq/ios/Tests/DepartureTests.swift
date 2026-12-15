import Testing
import Foundation
import SwiftData
@testable import ParadoxHQ

/// Signing out takes the work off the device, and never loses any of it.
@MainActor @Suite(.serialized)
struct DepartureTests {
    /// A device: its own store on disk, folders, settings and key.
    @MainActor final class Device {
        let folder = URL.temporaryDirectory.appending(path: "departure-\(UUID().uuidString)")
        let name = "departure-\(UUID().uuidString)"
        let defaults: UserDefaults
        let container: ModelContainer
        let vault: Vault
        let cloud: CloudSync
        let register = RegisterStore()
        let applications: ApplicationStore
        var key: Data? = Data(repeating: 7, count: 32)
        var context: ModelContext { container.mainContext }
        var store: URL { folder.appending(path: "shared/test.store") }

        init() throws {
            for part in ["shared", "support"] { try FileManager.default.createDirectory(at: folder.appending(path: part), withIntermediateDirectories: true) }
            defaults = UserDefaults(suiteName: name)!
            applications = ApplicationStore(file: folder.appending(path: "support/applications.waiting"),
                                            box: Strongbox(folder: folder) { _ in Data(repeating: 7, count: 32) })
            container = try ModelContainer(for: Project.self, FocusItem.self, Deadline.self, Note.self, Shortcut.self,
                                           configurations: ModelConfiguration(url: folder.appending(path: "shared/test.store")))
            vault = Vault(folder: folder.appending(path: "support/Backups"), usesKeychain: false)
            cloud = CloudSync(config: nil, file: folder.appending(path: "support/cloud-state.json"))
            cloud.defaults = defaults
        }

        func departure(owner: String = "u1|a@example.com") -> Departure {
            let key = key
            return Departure(context: context, cloud: cloud, vault: vault, register: register, applications: applications,
                             box: Strongbox(folder: folder.appending(path: "support/Sealed")) { _ in key },
                             defaults: defaults, support: folder.appending(path: "support"), owner: owner)
        }

        func fill() throws {
            let project = Project(name: "PHRASE-PROJECT")
            context.insert(project)
            let line = FocusItem(title: "PHRASE-LINE")
            context.insert(line)
            line.project = project
            let under = FocusItem(title: "PHRASE-UNDER")
            context.insert(under)
            under.parent = line
            context.insert(Note(text: "PHRASE-NOTE", project: project))
            context.insert(Deadline(title: "PHRASE-DEADLINE"))
            try CloudSync.adopt([:], base: [:], in: context)
            try context.save()
        }

        func rows() throws -> [CloudTable: [String: CloudRow]] {
            try CloudSync.rows(context).mapValues { Dictionary(uniqueKeysWithValues: $0.map { (CloudMerge.id($0), $0) }) }
        }

        /// As after a sync that went through: both sides hold what is here.
        func agree() throws {
            let rows = try rows()
            try cloud.remember(CloudState(account: "u1", base: Dictionary(uniqueKeysWithValues: rows.map { ($0.key.rawValue, $0.value) })))
        }

        /// Every file here that holds the words.
        func found(_ phrase: String) -> [String] {
            let all = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
            return all.filter { (try? Data(contentsOf: $0))?.range(of: Data(phrase.utf8)) != nil }.map(\.lastPathComponent)
        }
    }

    @Test func whatWasSyncedGoesAndLeavesNoWordsOnTheDisk() throws {
        let device = try Device()
        try device.fill()
        try device.agree()
        #expect(!device.found("PHRASE").isEmpty)
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        #expect(try device.rows().values.allSatisfy(\.isEmpty))
        #expect(device.found("PHRASE") == [])
        #expect(Leaving.stage(device.defaults) == 0 && Leaving.emptied(device.defaults))
        // The dated copies are locked away, not lost; the store is not in there, as the server has it.
        let box = device.departure().box
        let sealed = try #require(box.files.first.flatMap(box.open))
        #expect(sealed.rows == nil && sealed.copies.count == 1)
        #expect(device.departure().arrive())
        #expect(try device.rows().values.allSatisfy(\.isEmpty))
        #expect(device.vault.copies.count == 1 && box.files.isEmpty)
    }

    @Test func nothingHappensUnlessSomeoneSignedOut() throws {
        let device = try Device()
        try device.fill()
        #expect(device.departure().leave())
        #expect(try device.rows()[.notes]?.count == 1)
    }

    @Test func workNotYetSyncedComesBackExactlyWithItsEditsAndDeletions() throws {
        let device = try Device()
        try device.fill()
        try device.agree()
        let agreed = device.cloud.agreed.base
        // Offline: a line reworded, a deadline deleted, a note added.
        try #require(try device.context.fetch(FetchDescriptor<FocusItem>()).first { $0.title == "PHRASE-UNDER" }).title = "PHRASE-EDITED"
        for deadline in try device.context.fetch(FetchDescriptor<Deadline>()) { device.context.delete(deadline) }
        device.context.insert(Note(text: "PHRASE-NEW"))
        try device.context.save()
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        #expect(device.found("PHRASE") == [])
        #expect(try device.rows().values.allSatisfy(\.isEmpty))

        #expect(device.departure().arrive())
        // No profile was kept with it (this device has none), so the server's is to be taken.
        #expect(Leaving.emptied(device.defaults))
        let back = try device.rows()
        #expect(back[.items]?.values.contains { $0["title"] == .string("PHRASE-EDITED") } == true && back[.items]?.count == 2)
        // The next sync sends exactly the three changes.
        let state = device.cloud.agreed
        #expect(state.base == agreed)
        func plan(_ table: CloudTable) -> CloudMerge.Plan {
            CloudMerge.plan(local: Array((back[table] ?? [:]).values), remote: Array((agreed[table.rawValue] ?? [:]).values), base: state.base[table.rawValue] ?? [:])
        }
        #expect(plan(.items).changeThere.count == 1 && plan(.items).removeThere.isEmpty)
        #expect(plan(.deadlines).removeThere.count == 1 && plan(.notes).addThere.count == 1 && plan(.projects).isEmpty)
    }

    @Test func neverSyncedMeansKept() throws {
        let device = try Device()
        try device.fill()
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        #expect(device.departure().arrive())
        #expect(try device.rows()[.items]?.count == 2)
    }

    /// No key, so nothing can be locked away: then nothing is removed, and it is tried again.
    @Test func nothingIsRemovedWhenItCannotBeKept() throws {
        let device = try Device()
        try device.fill()
        device.key = nil
        Leaving.set(1, device.defaults)
        #expect(!device.departure().leave())
        #expect(try device.rows()[.notes]?.count == 1)
        #expect(Leaving.stage(device.defaults) == 1 && !device.vault.copies.isEmpty)
        device.key = Data(repeating: 9, count: 32)
        #expect(device.departure().leave())
        #expect(try device.rows().values.allSatisfy(\.isEmpty))
    }

    @Test func onlyTheOwnerGetsItBackAndOnlyWithTheKey() throws {
        let device = try Device()
        try device.fill()
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        device.departure(owner: "u2|b@example.com").arrive()
        #expect(try device.rows().values.allSatisfy(\.isEmpty))
        device.key = Data(repeating: 8, count: 32)
        device.departure().arrive()
        #expect(try device.rows().values.allSatisfy(\.isEmpty) && device.departure().box.files.count == 1)
        device.key = Data(repeating: 7, count: 32)
        // The same address under a new account number is still them.
        #expect(device.departure(owner: "u9|a@example.com").arrive())
        #expect(try device.rows()[.notes]?.count == 1)
    }

    /// The rule that matters most: an emptied device never deletes or overwrites anything on the server.
    @Test func anEmptiedDeviceSendsNothingUp() throws {
        let device = try Device()
        try device.fill()
        let mine = Project(name: "Words on the server", tint: 0x123456)
        mine.isPersonal = true
        device.context.insert(mine)
        try CloudSync.adopt([:], base: [:], in: device.context)
        try device.agree()
        let there = try CloudSync.rows(device.context)
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        device.departure().arrive()
        #expect(device.cloud.agreed.base.isEmpty)
        // What every start does: My list is made, with its stock words.
        Seed.ready(device.context)
        try CloudSync.adopt(there, base: [:], in: device.context)
        let local = try CloudSync.rows(device.context)
        let base = CloudSync.yielding(local, to: there, base: [:])
        for table in CloudTable.allCases {
            let plan = CloudMerge.plan(local: local[table] ?? [], remote: there[table] ?? [], base: base[table.rawValue] ?? [:])
            #expect(plan.addThere.isEmpty && plan.changeThere.isEmpty && plan.removeThere.isEmpty && plan.removeHere.isEmpty)
            #expect(Set(plan.putHere.map(CloudMerge.id)) == Set((there[table] ?? []).map(CloudMerge.id)))
        }
    }

    /// Closed half-way through, after the keeping and before the removing: it carries on, and keeps nothing twice.
    @Test func aSignOutCutShortIsFinished() throws {
        let device = try Device()
        try device.fill()
        Leaving.set(2, device.defaults)
        #expect(device.departure().leave())
        #expect(try device.rows().values.allSatisfy(\.isEmpty) && device.departure().box.files.isEmpty)
    }

    @Test func anOlderStoreInTheAppsOwnFolderGoesTooAndComesBack() throws {
        let device = try Device()
        try device.fill()
        try device.agree()
        let old = device.folder.appending(path: "support/default.store")
        try Data("PHRASE-OLD".utf8).write(to: old)
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        #expect(device.found("PHRASE") == [])
        device.departure().arrive()
        #expect(try Data(contentsOf: old) == Data("PHRASE-OLD".utf8))
    }

    @Test func changesToApplicationsStillToBeSentAreKept() throws {
        let device = try Device()
        device.applications.putBack(["a": ["status": .string("offer")]])
        Leaving.set(1, device.defaults)
        #expect(device.departure().leave())
        #expect(device.applications.unsent.isEmpty)
        #expect(device.departure().arrive())
        #expect(device.applications.unsent == ["a": ["status": .string("offer")]])
    }

    /// With the device's own Keychain: the key is made once, and is the same one afterwards.
    @Test func theRealKeyOpensWhatItLocked() throws {
        let device = try Device()
        let box = Strongbox(folder: device.folder.appending(path: "Sealed"), key: Strongbox.device.key)
        let sealed = Sealed(owner: "u1", made: Date(timeIntervalSince1970: 1), applications: ["a": ["notes": .string("PHRASE")]])
        #expect(box.put(sealed) && box.files.count == 1)
        #expect(device.found("PHRASE") == [] && box.files.first.flatMap(box.open) == sealed)
    }

    @Test func settingsCopiesNeverCarryASignOutUnderWay() {
        #expect(!SavedSettings.belongs(Leaving.key) && !SavedSettings.belongs(Leaving.emptiedKey))
    }
}
