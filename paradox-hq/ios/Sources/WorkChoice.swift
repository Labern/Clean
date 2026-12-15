import Foundation

/// The Work card's stretch of time, kept in step with the site and every other device through the
/// `settings` table (`dash/CONTRACT.md`, "The Work card's day"). The card itself reads the same keys
/// from this device, so it never waits for the server.
@MainActor enum WorkChoice {
    nonisolated static let span = "work-span", rolling = "work-rolling", on = WorkDay.key
    nonisolated static let keys = [span, rolling, on]
    /// A choice made here that the server has not taken yet: it wins over the server's at the next read.
    nonisolated static let unsent = "work-choice-unsent"
    /// What the server was last known to hold, so taking its answer isn't mistaken for a new choice.
    private static var known: CloudRow = [:]

    nonisolated static func here(_ defaults: UserDefaults = .standard) -> CloudRow {
        [span: .string(WorkSpan(rawValue: defaults.string(forKey: span) ?? "")?.rawValue ?? WorkSpan.day.rawValue),
         rolling: .bool(defaults.bool(forKey: rolling)),
         on: .string(defaults.string(forKey: on) ?? "")]
    }

    /// Takes what another device chose. Anything that isn't a choice this app knows is left alone.
    nonisolated static func take(_ rows: CloudRow, into defaults: UserDefaults = .standard) {
        if let text = rows[span]?.string, WorkSpan(rawValue: text) != nil { defaults.set(text, forKey: span) }
        if let flag = rows[rolling]?.bool { defaults.set(flag, forKey: rolling) }
        if let text = rows[on]?.string, text.isEmpty || text.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil { defaults.set(text, forKey: on) }
    }

    /// Something on the card was chosen.
    static func changed(cloud: CloudSync) async {
        guard !Launch.unlocked, here() != known else { return }
        UserDefaults.standard.set(true, forKey: unsent)
        await send(cloud: cloud)
    }

    static func pull(cloud: CloudSync) async {
        guard !Launch.unlocked else { return }
        if UserDefaults.standard.bool(forKey: unsent) { return await send(cloud: cloud) }
        guard let rows = await cloud.settings(keys), !UserDefaults.standard.bool(forKey: unsent) else { return }
        take(rows)
        known = here()
    }

    private static func send(cloud: CloudSync) async {
        let mine = here()
        guard await cloud.save(settings: mine) else { return }
        known = mine
        // Changed again on the way: that change sends itself.
        if here() == mine { UserDefaults.standard.removeObject(forKey: unsent) }
    }
}

extension CloudSync {
    /// The signed-in person's own settings, as the site keeps them. Nil when they couldn't be read.
    func settings(_ keys: [String]) async -> CloudRow? {
        guard available, signedIn, let api, let rows = try? await api.rows("settings"),
              let me = await api.account.userID?.lowercased() else { return nil }
        var found: CloudRow = [:]
        for row in rows where row["owner"]?.string?.lowercased() == me {
            if let key = row["key"]?.string, keys.contains(key) { found[key] = row["value"] }
        }
        return found
    }

    func save(settings: CloudRow) async -> Bool {
        guard available, signedIn, let api, let me = await api.account.userID?.lowercased() else { return false }
        let rows: [CloudRow] = settings.map { ["owner": .string(me), "key": .string($0.key), "value": $0.value] }
        return (try? await api.put(rows, in: "settings", key: "owner,key")) != nil
    }
}
