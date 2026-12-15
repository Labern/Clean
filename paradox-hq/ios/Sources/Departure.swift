import Foundation
import SwiftData
import SwiftUI
import CryptoKit
import SQLite3

// Signing out takes the person's work off the device.
//
// What the server is known to hold is removed: it comes back with the next sign-in. What it isn't known to
// hold is kept, locked, in one file only this app can open, and put back when its owner signs in again:
//
// - lists, notes, deadlines and links changed here and not yet taken by the server. When anything at all is
//   unsent, the whole store goes in, with what the two sides last agreed on, so that the next sync can tell
//   an edit from a deletion;
// - the profile and its photo, when they or anything else is unsent: a blank one beside the old agreement
//   would read as an edit, and go up over the real one;
// - ideas and applications still to be sent;
// - the dated copies in Backups, which hold older versions the server never had;
// - a store left behind by an older build.
//
// The copies in the Keychain (`Vault`) are left alone: iOS keeps those locked, and they are what survives
// deleting the app. So is a backup folder chosen by hand.
//
// The order is what makes it safe. Nothing is removed until the locked file has been written, read back and
// compared. What the two sides agreed on goes before the store does, and `emptied` is set before that: an
// emptied device can then never be mistaken for one where everything was deleted.

/// What is kept, locked, while nobody is signed in.
nonisolated struct Sealed: Codable, Equatable, Sendable {
    nonisolated struct Copy: Codable, Equatable, Sendable {
        var name: String
        var made: Date
        var data: Data
    }
    var version = 1
    /// Who it belongs to, as `Entry.owner` has it.
    var owner: String
    var made: Date
    /// Every row of the store, by table, and what was last agreed with the server. Nil when all of it was synced.
    var rows: [String: [CloudRow]]? = nil
    var state: CloudState? = nil
    /// The profile as it was, with the rows.
    var profile: Profile.Kept? = nil
    /// The device was still waiting for its first sync after an earlier sign-out.
    var emptied: Bool? = nil
    var register: RegisterStore.Kept? = nil
    var applications: [String: CloudRow] = [:]
    var copies: [Copy] = []
    var older: [Copy] = []

    var isEmpty: Bool { rows == nil && register == nil && applications.isEmpty && copies.isEmpty && older.isEmpty }
}

/// The locked file: compressed, then sealed with a key that is only in the Keychain.
nonisolated struct Strongbox: Sendable {
    static let keyName = "sealed-key"
    var folder: URL
    var key: @Sendable (_ make: Bool) -> Data?

    static let device = Strongbox(folder: .applicationSupportDirectory.appending(path: "Sealed")) { make in
        if let held = Keychain.data(keyName), held.count == 32 { return held }
        guard make else { return nil }
        let fresh = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        // It goes with the device's own backup, as the file does: one is no use without the other.
        guard Keychain.setData(fresh, for: keyName, travels: true), Keychain.data(keyName) == fresh else { return nil }
        return fresh
    }

    var files: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "sealed" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Anything small, sealed the same way.
    func seal(_ plain: Data) -> Data? {
        guard let secret = key(true) else { return nil }
        return try? AES.GCM.seal(plain, using: SymmetricKey(data: secret)).combined
    }

    func unseal(_ data: Data) -> Data? {
        guard let secret = key(false), let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: SymmetricKey(data: secret))
    }

    /// Writes it, and opens it again to be sure. Only then is it true.
    func put(_ sealed: Sealed) -> Bool {
        guard let secret = key(true), let plain = try? JSONEncoder().encode(sealed),
              let packed = try? (plain as NSData).compressed(using: .zlib) as Data,
              let box = try? AES.GCM.seal(packed, using: SymmetricKey(data: secret)).combined else { return false }
        let target = folder.appending(path: "\(Int(sealed.made.timeIntervalSince1970 * 1000)).sealed")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try box.write(to: target, options: [.atomic, .completeFileProtection])
            guard open(target) == sealed else { throw CocoaError(.fileReadCorruptFile) }
            return true
        } catch {
            try? FileManager.default.removeItem(at: target)
            return false
        }
    }

    func open(_ file: URL) -> Sealed? {
        guard let secret = key(false), let data = try? Data(contentsOf: file),
              let box = try? AES.GCM.SealedBox(combined: data),
              let packed = try? AES.GCM.open(box, using: SymmetricKey(data: secret)),
              let plain = try? (packed as NSData).decompressed(using: .zlib) as Data else { return nil }
        return try? JSONDecoder().decode(Sealed.self, from: plain)
    }
}

/// How far a sign-out has got, and whether this device was emptied by one. Kept in the app's settings, so a
/// sign-out cut short (the app was closed) is finished the next time it opens.
nonisolated enum Leaving {
    static let key = "leaving", emptiedKey = "emptied"
    /// 0: nothing to do. 1: signed out, nothing removed yet. 2: what had to be kept is locked away; the rest goes.
    static func stage(_ defaults: UserDefaults = .standard) -> Int { defaults.integer(forKey: key) }
    static func set(_ stage: Int, _ defaults: UserDefaults = .standard) {
        if stage == 0 { defaults.removeObject(forKey: key) } else { defaults.set(stage, forKey: key) }
    }
    /// The next sync takes the server's word for everything both sides have.
    static func emptied(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: emptiedKey) }
    static func set(emptied: Bool, _ defaults: UserDefaults = .standard) {
        if emptied { defaults.set(true, forKey: emptiedKey) } else { defaults.removeObject(forKey: emptiedKey) }
    }
}

/// Taking the work off the device, and putting back what was kept.
@MainActor struct Departure {
    let context: ModelContext
    let cloud: CloudSync
    let vault: Vault
    let register: RegisterStore
    let applications: ApplicationStore
    var record: RecordStore? = nil
    var work: WorkStore? = nil
    var money: MoneyStore? = nil
    var profile: Profile? = nil
    var box = Strongbox.device
    var defaults = UserDefaults.standard
    var support = URL.applicationSupportDirectory
    var owner = Entry.owner ?? ""

    // MARK: Leaving

    /// Finishes a sign-out. Does nothing unless one is under way, and can be run again after being cut short.
    /// False when what isn't on the server couldn't be locked away: then nothing at all is removed.
    @discardableResult
    func leave(now: Date = .now) -> Bool {
        guard !Launch.unlocked, Leaving.stage(defaults) > 0 else { return true }
        if Leaving.stage(defaults) == 1 {
            // One last dated copy, as whenever the app is left.
            vault.save(context, now: now)
            guard let sealed = try? keep(now: now), sealed.isEmpty || box.put(sealed) else { return false }
            Leaving.set(emptied: true, defaults)
            Leaving.set(2, defaults)
        }
        // What was agreed goes first: without it, an empty store can't be read as "everything was deleted".
        guard cloud.forget() else { return false }
        do {
            for line in try context.fetch(FetchDescriptor<FocusItem>()) where line.parent == nil { context.delete(line) }
            for note in try context.fetch(FetchDescriptor<Note>()) { context.delete(note) }
            for deadline in try context.fetch(FetchDescriptor<Deadline>()) { context.delete(deadline) }
            for link in try context.fetch(FetchDescriptor<Shortcut>()) { context.delete(link) }
            for project in try context.fetch(FetchDescriptor<Project>()) { context.delete(project) }
            try context.save()
        } catch {
            context.rollback()
            return false
        }
        for store in stores { Self.scrub(store) }
        for file in olderFiles { try? FileManager.default.removeItem(at: file) }
        // Builds from before the shared folder kept the widgets' lines here; nothing has read them since.
        try? FileManager.default.removeItem(at: support.deletingLastPathComponent().appending(path: "Preferences/\(WidgetSnapshot.group).plist"))
        vault.empty()
        register.clear()
        applications.clear()
        record?.clear()
        work?.clear()
        money?.clear()
        profile?.clear()
        // What has been announced: ids of payments. Nothing is announced twice without it: the first look says nothing.
        defaults.removeObject(forKey: "seen")
        Leaving.set(0, defaults)
        return true
    }

    /// Everything here that the server isn't known to hold.
    private func keep(now: Date) throws -> Sealed {
        if context.hasChanges { try context.save() }
        // A record made since the last sync has no id yet.
        try CloudSync.adopt([:], base: [:], in: context)
        let rows = try CloudSync.rows(context)
        let state = cloud.agreed
        var sealed = Sealed(owner: owner, made: Date(timeIntervalSince1970: (now.timeIntervalSince1970 * 1000).rounded() / 1000))
        let emptied = Leaving.emptied(defaults)
        if Self.unsent(rows, base: state.base) || profile.map({ cloud.unsent($0, emptied: emptied) }) == true {
            sealed.rows = Dictionary(uniqueKeysWithValues: rows.map { ($0.key.rawValue, $0.value) })
            sealed.state = state
            sealed.profile = profile?.kept
            sealed.emptied = emptied
        }
        sealed.register = register.waitingToSend
        sealed.applications = applications.waitingToSend
        sealed.copies = try vault.copies.map { try Self.copy(vault.file($0), made: $0.made) }
        sealed.older = try olderFiles.map { try Self.copy($0, made: now) }
        return sealed
    }

    private static func copy(_ file: URL, made: Date) throws -> Sealed.Copy {
        Sealed.Copy(name: file.lastPathComponent, made: Date(timeIntervalSince1970: made.timeIntervalSince1970.rounded()),
                    data: try Data(contentsOf: file))
    }

    /// Anything here that differs from what both sides last agreed on: added, changed or deleted.
    nonisolated static func unsent(_ rows: [CloudTable: [CloudRow]], base: [String: [String: CloudRow]]) -> Bool {
        CloudTable.allCases.contains { table in
            let here = Dictionary((rows[table] ?? []).map { (CloudMerge.id($0), $0) }, uniquingKeysWith: { a, _ in a })
            return here != (base[table.rawValue] ?? [:])
        }
    }

    private var stores: [URL] {
        context.container.configurations.filter { !$0.isStoredInMemoryOnly }.map(\.url)
    }

    /// Before widgets, the store was in the app's own folder; it has been in the shared one since, and the old
    /// one was never read again. Never the store in use.
    private var olderFiles: [URL] {
        let old = support.appending(path: "default.store")
        guard !stores.contains(where: { $0.standardizedFileURL.resolvingSymlinksInPath() == old.standardizedFileURL.resolvingSymlinksInPath() }) else { return [] }
        return ["", "-wal", "-shm"].map { support.appending(path: "default.store\($0)") }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }

    /// Deleted rows leave their words in the file's free pages and its log. This writes the file afresh without them.
    nonisolated static func scrub(_ store: URL) {
        var db: OpaquePointer? = nil
        guard sqlite3_open_v2(store.path(percentEncoded: false), &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return
        }
        sqlite3_busy_timeout(db, 3000)
        for step in ["PRAGMA wal_checkpoint(TRUNCATE)", "VACUUM", "PRAGMA wal_checkpoint(TRUNCATE)"] { sqlite3_exec(db, step, nil, nil, nil) }
        sqlite3_close(db)
    }

    // MARK: Coming back

    /// Once signed in: puts back what was kept. True when this device was emptied or had something kept, so
    /// it isn't taken for a fresh install.
    @discardableResult
    func arrive() -> Bool {
        guard !Launch.unlocked else { return false }
        // Signed in again before the sign-out had finished: finish it first. If what is unsent still can't be
        // locked away, nothing has been removed, so the sign-out is simply over; it mustn't happen later, signed in.
        if !leave(), Leaving.stage(defaults) == 1 { Leaving.set(0, defaults) }
        var known = Leaving.emptied(defaults)
        for file in box.files {
            guard let sealed = box.open(file), sealed.owner.isEmpty || owner.isEmpty || Self.same(sealed.owner, owner) else {
                vault.trouble("Some work kept at the last sign-out couldn't be opened. It's still on this \(Device.name).")
                continue
            }
            known = true
            do {
                if let rows = sealed.rows {
                    guard try context.fetchCount(FetchDescriptor<Project>()) == 0, try context.fetchCount(FetchDescriptor<Note>()) == 0 else {
                        throw CocoaError(.fileWriteFileExists)
                    }
                    var plans: [CloudTable: CloudMerge.Plan] = [:]
                    for table in CloudTable.allCases { plans[table] = CloudMerge.Plan(putHere: rows[table.rawValue] ?? []) }
                    try CloudSync.apply(plans, to: context)
                    try context.save()
                    // With what was agreed, the next sync sends the edits and the deletions, and nothing else.
                    var state = sealed.state ?? CloudState()
                    var emptied = sealed.emptied ?? false
                    if let kept = sealed.profile {
                        profile?.putBack(kept)
                    } else {
                        // No profile in there: the one here is blank, so the server's is taken.
                        state.base["profiles"] = nil
                        state.photoPath = nil
                        state.photoMark = nil
                        emptied = true
                    }
                    try cloud.remember(state)
                    Leaving.set(emptied: emptied, defaults)
                }
                for copy in sealed.older {
                    let target = support.appending(path: copy.name)
                    if !FileManager.default.fileExists(atPath: target.path(percentEncoded: false)) { try copy.data.write(to: target, options: .atomic) }
                }
                try vault.put(sealed.copies)
                if let kept = sealed.register { register.putBack(kept) }
                applications.putBack(sealed.applications)
                try FileManager.default.removeItem(at: file)
            } catch {
                context.rollback()
                vault.trouble("Some work kept at the last sign-out couldn't be put back. It's still on this \(Device.name).")
            }
        }
        return known
    }

    /// Either the account's number or its address is enough, as for `Entry.admits`.
    nonisolated static func same(_ one: String, _ other: String) -> Bool {
        !Set(one.split(separator: "|")).isDisjoint(with: other.split(separator: "|"))
    }
}

/// While the last changes are sent: nothing of the app is on screen, or can be changed.
struct LeavingView: View {
    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            VStack(spacing: 18) {
                StarSpinner(size: 34)
                Text("Signing out")
                    .font(Face.style(.subheadline))
                    .foregroundStyle(Ink.muted)
            }
        }
    }
}
