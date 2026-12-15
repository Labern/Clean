import Foundation
import Testing
@testable import ParadoxHQ

struct UnkeptTests {
    @Test func nothingTheServerSaysIsKept() {
        let setup = URLSession.unkept.configuration
        #expect(setup.urlCache == nil)
        #expect(setup.httpCookieStorage == nil)
    }

    @Test func whatOlderBuildsLeftIsWiped() throws {
        let caches = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let folder = caches.appending(path: "example.app")
        try FileManager.default.createDirectory(at: folder.appending(path: "fsCachedData"), withIntermediateDirectories: true)
        for name in ["Cache.db", "Cache.db-wal", "fsCachedData/one", "other"] { try Data("x".utf8).write(to: folder.appending(path: name)) }
        WebCache.wipe(in: caches, bundle: "example.app")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path()) == ["other"])
    }
}
