import Foundation

/// The only way this app talks to a server. The shared session keeps every answer it can in a file in Caches, in
/// plain form: lists, notes and applications were still there after signing out (found on the iPad, 2026-12-15).
nonisolated extension URLSession {
    static let unkept = URLSession(configuration: .unkept)
}

nonisolated extension URLSessionConfiguration {
    /// Nothing on disk: no cache, no cookies, no credentials.
    static var unkept: URLSessionConfiguration {
        let setup = URLSessionConfiguration.ephemeral
        setup.urlCache = nil
        setup.requestCachePolicy = .reloadIgnoringLocalCacheData
        setup.httpCookieStorage = nil
        setup.urlCredentialStorage = nil
        #if DEBUG
        // The tests' stand-in for the server, there only while they run.
        if let stub = NSClassFromString("CloudStub") { setup.protocolClasses = [stub] + (setup.protocolClasses ?? []) }
        #endif
        return setup
    }
}

nonisolated enum WebCache {
    /// Wipes what older builds left, before anything is on screen.
    static func wipe(in caches: URL = .cachesDirectory, bundle: String? = Bundle.main.bundleIdentifier) {
        URLCache.shared.removeAllCachedResponses()
        URLCache.shared = URLCache(memoryCapacity: 0, diskCapacity: 0)
        guard let bundle else { return }
        let folder = caches.appending(path: bundle)
        for name in ["Cache.db", "Cache.db-shm", "Cache.db-wal", "fsCachedData"] {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }
}
