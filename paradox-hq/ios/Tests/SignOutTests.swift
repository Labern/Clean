import Testing
import Foundation
import SwiftData
import UIKit
@testable import ParadoxHQ

/// A stand-in for the dashboard's server: tables in memory, answered over the app's own requests.
@objc(CloudStub) nonisolated final class CloudStub: URLProtocol, @unchecked Sendable {
    nonisolated final class Server: @unchecked Sendable {
        private let lock = NSLock()
        private var _tables: [String: [String: CloudRow]] = [:]
        private var _wrote: [String] = []
        private var _photos: [String: Data] = [:]
        var photos: [String: Data] { get { lock.withLock { _photos } } set { lock.withLock { _photos = newValue } } }
        private var _slow = 0.0
        var slowWrites: Double { get { lock.withLock { _slow } } set { lock.withLock { _slow = newValue } } }
        private var _delay = 0.0, _down = false, _refuses = false, _asked = 0
        func with<T>(_ body: (Server) -> T) -> T { lock.withLock { body(self) } }
        var tables: [String: [String: CloudRow]] { get { lock.withLock { _tables } } set { lock.withLock { _tables = newValue } } }
        var wrote: [String] { get { lock.withLock { _wrote } } set { lock.withLock { _wrote = newValue } } }
        var delay: Double { get { lock.withLock { _delay } } set { lock.withLock { _delay = newValue } } }
        var down: Bool { get { lock.withLock { _down } } set { lock.withLock { _down = newValue } } }
        var refuses: Bool { get { lock.withLock { _refuses } } set { lock.withLock { _refuses = newValue } } }
        var asked: Int { get { lock.withLock { _asked } } set { lock.withLock { _asked = newValue } } }
    }
    static let server = Server()

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "stub.invalid" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    private var body: Data {
        if let data = request.httpBody { return data }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data(), buffer = [UInt8](repeating: 0, count: 65_536)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 { data.append(contentsOf: buffer[..<count]) }
        return data
    }

    override func startLoading() {
        let server = Self.server
        server.asked += 1
        Thread.sleep(forTimeInterval: server.delay + (request.httpMethod == "GET" || request.url?.path().contains("auth/") == true ? 0 : server.slowWrites))
        // Called off before it arrived.
        if let state = task?.state, state == .canceling || state == .completed { return }
        guard !server.down else { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)); return }
        let (code, data) = answer(server)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    private func answer(_ server: Server) -> (Int, Data) {
        let url = request.url!, method = request.httpMethod ?? "GET", table = url.lastPathComponent
        if url.path().contains("functions/v1/hq") {
            server.wrote.append("hq " + String(decoding: body, as: UTF8.self))
            return server.refuses ? (401, Data(#"{"error":"A valid token is required"}"#.utf8)) : (200, Data(#"{"messages":[]}"#.utf8))
        }
        if url.path().contains("auth/v1/user") || url.path().contains("auth/v1/recover") || url.path().contains("rpc/password_changed") {
            server.wrote.append("\(method) \(url.path()) \(String(decoding: body, as: UTF8.self))")
            return (200, Data("{}".utf8))
        }
        if url.path().contains("auth/v1/token") {
            if server.refuses { return (400, Data(#"{"error_description":"refused"}"#.utf8)) }
            return (200, Data(#"{"access_token":"a","refresh_token":"r","expires_in":3600,"user":{"id":"u1","email":"a@example.com"}}"#.utf8))
        }
        // The photo: taken and handed back, as the real one does.
        if let range = url.path().range(of: "storage/v1/object/") {
            let path = url.path()[range.upperBound...].replacingOccurrences(of: "authenticated/", with: "")
            if method == "POST" {
                server.photos[path] = body
                server.wrote.append("upload")
                return (200, Data("{}".utf8))
            }
            return server.photos[path].map { (200, $0) } ?? (404, Data("{}".utf8))
        }
        guard url.path().contains("rest/v1/") else { return (404, Data("{}".utf8)) }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value ?? ""
        switch method {
        case "GET":
            return (200, (try? JSONEncoder().encode(Array((server.tables[table] ?? [:]).values))) ?? Data())
        case "POST":
            for row in (try? JSONDecoder().decode([CloudRow].self, from: body)) ?? [] {
                server.tables[table, default: [:]][CloudMerge.id(row)] = row
                server.wrote.append("add \(table)")
            }
        case "PATCH":
            let id = query.replacingOccurrences(of: "eq.", with: "")
            server.tables[table]?[id]?.merge((try? JSONDecoder().decode(CloudRow.self, from: body)) ?? [:]) { $1 }
            server.wrote.append("change \(table)")
        case "DELETE":
            for id in (server.tables[table] ?? [:]).keys where query.contains(id) { server.tables[table]?[id] = nil }
            server.wrote.append("delete \(table)")
        default: break
        }
        return (200, Data("[]".utf8))
    }
}

/// Signing out and in against a server, through the app's own sync.
@MainActor @Suite(.serialized)
struct SignOutTests {
    let device: DepartureTests.Device
    let cloud: CloudSync
    let profile: Profile
    let server = CloudStub.server

    init() async throws {
        device = try DepartureTests.Device()
        cloud = CloudSync(config: CloudConfig(url: URL(string: "https://stub.invalid")!, key: "k"),
                          file: device.folder.appending(path: "support/cloud-state.json"), signedIn: false)
        cloud.defaults = device.defaults
        profile = Profile(folder: device.folder.appending(path: "support/Profile"))
        server.delay = 0; server.slowWrites = 0; server.down = false; server.refuses = false
        // The server's own, with words the app's stock ones must never replace.
        let helper = try DepartureTests.Device()
        try helper.fill()
        let mine = Project(name: "Mine on the server", tint: 0x123456)
        mine.isPersonal = true
        helper.context.insert(mine)
        try CloudSync.adopt([:], base: [:], in: helper.context)
        var tables: [String: [String: CloudRow]] = [:]
        for (table, rows) in try helper.rows() { tables[table.rawValue] = rows }
        tables["profiles"] = ["u1": ["id": .string("u1"), "name": .string("Server Name"), "worn": .array([.string("Writer")]), "roles": .array([]),
                                     "framing": .object(["x": .number(0.4), "y": .number(0.4), "zoom": .number(1.5)]), "photo": .null]]
        server.tables = tables
        server.photos = [:]
        server.wrote = []
        server.asked = 0
    }

    func departure() -> Departure {
        var departure = device.departure()
        departure = Departure(context: device.context, cloud: cloud, vault: device.vault, register: device.register, applications: device.applications,
                              profile: profile, box: departure.box, defaults: device.defaults, support: departure.support, owner: departure.owner)
        return departure
    }

    /// What the app does on the way in.
    func enter() async {
        #expect(await cloud.signIn(email: "a@example.com", password: "x", new: false))
        departure().arrive()
        Seed.ready(device.context)
        cloud.start(device.context, profile: profile)
        await settle()
    }

    func settle() async {
        for _ in 0..<200 where cloud.last == nil || cloud.busy { try? await Task.sleep(for: .milliseconds(25)) }
    }

    func leave(patience: TimeInterval = 5) async {
        await cloud.signOut(patience: patience)
        #expect(departure().leave())
    }

    @Test func outAndInAgainLeavesTheServerExactlyAsItWas() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        #expect(server.asked > 0 && cloud.problem == "")
        let before = server.tables
        #expect(try device.rows()[.items]?.count == 2 && profile.name == "Server Name")
        server.wrote = []
        for _ in 0..<2 {
            await leave()
            #expect(!cloud.signedIn && profile.name != "Server Name")
            #expect(try device.rows().values.allSatisfy(\.isEmpty) && device.found("PHRASE") == [])
            await enter()
            #expect(try device.rows()[.items]?.count == 2 && device.rows()[.notes]?.count == 1 && profile.name == "Server Name")
        }
        #expect(server.wrote == [])
        #expect(server.tables == before)
        await leave()
    }

    /// The password is kept only while signed in, and one left by an older build goes the next time it opens.
    @Test func signingOutForgetsThePassword() async throws {
        await enter()
        #expect(Keychain.get(CloudAccount.passwordKey) == "x")
        await leave()
        #expect(Keychain.get(CloudAccount.passwordKey) == nil)
        Keychain.set("old", for: CloudAccount.passwordKey)
        _ = CloudSync(config: cloud.config, file: device.folder.appending(path: "other.json"))
        #expect(Keychain.get(CloudAccount.passwordKey) == nil)
    }

    @Test func theLastChangesAreSentBeforeLeaving() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        device.context.insert(Note(text: "Written just before"))
        await leave()
        #expect(server.tables["notes"]?.values.contains { $0["text"] == .string("Written just before") } == true)
        #expect(device.departure().box.files.compactMap(device.departure().box.open).allSatisfy { $0.rows == nil })
    }

    @Test func offlineTheChangesWaitAndGoUpAtTheNextSignIn() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        server.down = true
        device.context.insert(Note(text: "Written offline"))
        for deadline in try device.context.fetch(FetchDescriptor<Deadline>()) { device.context.delete(deadline) }
        await leave()
        #expect(try device.rows().values.allSatisfy(\.isEmpty) && device.found("Written offline") == [])
        #expect(server.tables["deadlines"]?.count == 1)
        server.down = false
        server.wrote = []
        await enter()
        #expect(server.tables["notes"]?.count == 2 && server.tables["deadlines"]?.isEmpty == true && server.tables["items"]?.count == 2)
        #expect(Set(server.wrote) == ["add notes", "delete deadlines"])
        await leave()
    }

    /// Something else was unsent, so what was agreed is put back: the blanked profile must not read as an edit.
    @Test func theProfileOnTheServerSurvivesUnsentWork() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        let before = server.tables["profiles"]
        #expect(profile.name == "Server Name")
        server.down = true
        device.context.insert(Note(text: "Written offline"))
        await leave()
        server.down = false
        server.wrote = []
        await enter()
        #expect(cloud.problem == "", "the sync finished")
        #expect(server.tables["profiles"] == before)
        #expect(profile.name == "Server Name" && profile.worn == ["Writer"])
        #expect(server.wrote == ["add notes"])
        await leave()
    }

    /// A name changed offline, with nothing else unsent, goes up at the next sign-in.
    @Test func aProfileChangedOfflineIsKept() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        server.down = true
        profile.name = "Changed offline"
        await leave()
        #expect(profile.name != "Changed offline" && device.found("Changed offline") == [])
        server.down = false
        await enter()
        #expect(profile.name == "Changed offline")
        #expect(server.tables["profiles"]?["u1"]?["name"] == .string("Changed offline"))
        await leave()
    }

    /// Signed in with no connection, then out again before the first sync: the stock profile never goes up.
    @Test func leavingBeforeTheFirstSyncChangesNothingOnTheServer() async throws {
        Leaving.set(emptied: true, device.defaults)
        let before = server.tables
        #expect(await cloud.signIn(email: "a@example.com", password: "x", new: false))
        server.down = true
        departure().arrive()
        Seed.ready(device.context)
        cloud.start(device.context, profile: profile)
        try await Task.sleep(for: .milliseconds(300))
        await leave()
        server.down = false
        await enter()
        #expect(cloud.problem == "" && profile.name == "Server Name")
        #expect(server.wrote == [] && server.tables == before)
        await leave()
    }

    /// A photo on the server comes back after a sign-out, and the same one is never sent again.
    @Test func thePhotoComesBack() async throws {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).jpegData(withCompressionQuality: 0.9) { $0.fill(CGRect(x: 0, y: 0, width: 20, height: 40)) }
        server.photos["profile/u1/photo.jpg"] = photo
        server.tables["profiles"]?["u1"]?["photo"] = .string("u1/photo.jpg")
        Leaving.set(emptied: true, device.defaults)
        await enter()
        #expect(profile.photoBytes == photo)
        for offline in [false, true] {
            if offline {
                server.down = true
                device.context.insert(Note(text: "Written offline"))
            }
            server.wrote = []
            await leave()
            #expect(profile.photo == nil)
            server.down = false
            await enter()
            #expect(cloud.problem == "" && profile.photoBytes == photo)
            #expect(server.wrote == (offline ? ["add notes"] : []) && server.photos.count == 1)
        }
        await leave()
    }

    /// A photo changed offline is kept, and reaches the server.
    @Test func aPhotoChangedOfflineGoesUpAtTheNextSignIn() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        server.down = true
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 60, height: 60)).jpegData(withCompressionQuality: 0.9) { $0.fill(CGRect(x: 0, y: 0, width: 60, height: 20)) }
        #expect(profile.setPhoto(photo))
        let chosen = profile.photoBytes
        await leave()
        server.down = false
        server.wrote = []
        await enter()
        #expect(cloud.problem == "" && profile.photoBytes == chosen)
        #expect(server.wrote == ["upload", "change profiles"] && Array(server.photos.values) == [chosen])
        await leave()
    }

    /// The photo's file has gone missing here: it is fetched again, never taken as removed or replaced.
    @Test func aMissingPhotoFileIsFetchedAgain() async throws {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40)).jpegData(withCompressionQuality: 0.9) { $0.fill(CGRect(x: 0, y: 0, width: 20, height: 40)) }
        server.photos["profile/u1/photo.jpg"] = photo
        server.tables["profiles"]?["u1"]?["photo"] = .string("u1/photo.jpg")
        Leaving.set(emptied: true, device.defaults)
        await enter()
        let before = server.tables
        server.wrote = []
        try FileManager.default.removeItem(at: device.folder.appending(path: "support/Profile/photo.jpg"))
        await cloud.pass()
        await settle()
        #expect(cloud.problem == "" && profile.photoBytes == photo)
        #expect(server.wrote == [] && server.tables == before)
        await leave()
    }

    /// What is unsent can't be locked away, and the owner signs in again: nothing is removed, then or later.
    @Test func aSignOutThatCouldNotFinishIsDroppedAtTheNextSignIn() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        server.down = true
        device.context.insert(Note(text: "Written offline"))
        device.key = nil
        await cloud.signOut(patience: 1)
        #expect(!departure().leave() && Leaving.stage(device.defaults) == 1)
        server.down = false
        await enter()
        #expect(Leaving.stage(device.defaults) == 0)
        let here = try device.rows()[.notes]?.count
        #expect(server.tables["notes"]?.count == 2 && here == 2)
        device.key = Data(repeating: 7, count: 32)
        await leave()
    }

    /// The sync was still waiting on a slow server when the device was emptied.
    @Test func aSyncUnderWayCannotWriteAfterwards() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        let before = server.tables
        server.wrote = []
        server.delay = 0.3
        Task { await cloud.pass() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(cloud.busy)
        await leave(patience: 0)
        server.delay = 0
        try await Task.sleep(for: .seconds(2.5))
        #expect(try device.rows().values.allSatisfy(\.isEmpty))
        #expect(cloud.agreed.base.isEmpty && server.wrote == [] && server.tables == before)
    }

    /// Signing out gave up waiting on a write: it is called off, so it can't land later over something newer.
    @Test func aWriteStillOnItsWayIsCalledOff() async throws {
        Leaving.set(emptied: true, device.defaults)
        await enter()
        let note = try #require(try device.context.fetch(FetchDescriptor<Note>()).first)
        note.text = "Older words"
        try device.context.save()
        server.wrote = []
        Task { await cloud.pass() }
        // Let it read everything, then hold it on the write.
        server.slowWrites = 1.5
        try await Task.sleep(for: .milliseconds(500))
        #expect(cloud.busy)
        await cloud.signOut(patience: 0)
        #expect(!cloud.busy)
        let id = try #require(server.tables["notes"]?.keys.first)
        server.tables["notes"]?[id]?["text"] = .string("Newer, from elsewhere")
        #expect(departure().leave())
        try await Task.sleep(for: .seconds(2))
        #expect(server.wrote == [] && server.tables["notes"]?[id]?["text"] == .string("Newer, from elsewhere"))
        server.slowWrites = 0
        // The edit that never went is kept, not lost.
        #expect(departure().box.files.compactMap(departure().box.open).contains { $0.rows != nil })
    }

    @Test func refusedByTheServerCountsAsSignedOut() async throws {
        Leaving.set(emptied: true, device.defaults)
        server.refuses = true
        let fresh = CloudSync(config: CloudConfig(url: URL(string: "https://stub.invalid")!, key: "k"),
                              file: device.folder.appending(path: "support/cloud-state.json"), signedIn: true)
        fresh.defaults = device.defaults
        #expect(Keychain.set("old", for: CloudAccount.renewalKey), "The Keychain works here")
        Keychain.delete(CloudAccount.passwordKey)
        fresh.start(device.context, profile: profile)
        for _ in 0..<100 where fresh.signedIn { try await Task.sleep(for: .milliseconds(25)) }
        #expect(Keychain.get(CloudAccount.passwordKey) == nil)
        #expect(!fresh.signedIn && Leaving.stage(device.defaults) == 1)
        // No connection is not a refusal.
        let offline = CloudSync(config: fresh.config, file: device.folder.appending(path: "other.json"), signedIn: true)
        offline.defaults = UserDefaults(suiteName: device.name + "2")!
        server.down = true
        Keychain.set("old", for: CloudAccount.renewalKey)
        offline.start(device.context, profile: profile)
        try await Task.sleep(for: .seconds(0.6))
        #expect(offline.signedIn && Leaving.stage(offline.defaults) == 0)
        offline.pause()
        Keychain.delete(CloudAccount.renewalKey)
    }
}
