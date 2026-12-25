// Focus — accounts, licences and the free Pro days.
//
// How a purchase becomes Pro: the buyer pays on the site, signs in here with the same email (a 6-digit code, no
// password), and the server answers with a licence: a short signed statement of what this Mac may do. Focus checks the
// signature itself, so Pro keeps working offline until the licence runs out (14 days; it is renewed daily).
// The server's half is paradoxica-hub `sites/paradoxica.uk/api/account.php`.
//
// Only copies built for customers enforce any of this (Info.plist `FocusRelease`, set by `FOCUS_RELEASE=1 build.sh`).
// A copy built any other way behaves as it always has: nothing locks unless View As says so.
import AppKit
import CryptoKit
import IOKit
import Security
import SwiftUI

enum Licence {
    /// A copy built for customers.
    static let marketed = Bundle.main.infoDictionary?["FocusRelease"] as? Bool ?? false
    static let testRun = CommandLine.arguments.contains { $0.hasPrefix("--selftest") || $0.hasPrefix("--render") }
    static var forced: Bool?                                       // the tests turn enforcement on without a customer's copy
    /// Whether Basic, the free days and Pro are real in this copy.
    static var enforced: Bool { forced ?? (marketed && !testRun) }

    struct Grant: Decodable, Equatable {
        let v: Int, email: String, tier: String, plan: String?, device: String, iat: Int, exp: Int
    }
    /// The server's public key (GET /api/account/licence-key). Its private half never leaves the server.
    static let serverKey = "Dglbto_azGBmnf9jOZN159dQ7hvF8oMSodHEOUvPvwo"

    static func unbase64url(_ s: String) -> Data? {
        var t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while t.count % 4 != 0 { t += "=" }
        return Data(base64Encoded: t)
    }
    /// The licence's contents, only if the server signed it, for this Mac, and it hasn't run out.
    static func read(_ text: String, device: String, now: Date = Date(), key: String = serverKey) -> Grant? {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2, let k = unbase64url(key), let sig = unbase64url(parts[1]), let body = unbase64url(parts[0]),
              let pub = try? Curve25519.Signing.PublicKey(rawRepresentation: k),
              pub.isValidSignature(sig, for: Data(parts[0].utf8)),
              let g = try? JSONDecoder().decode(Grant.self, from: body),
              g.v == 1, g.device == device, Double(g.exp) > now.timeIntervalSince1970 else { return nil }
        return g
    }
    static var pro: Bool { Account.shared.grant.map { $0.tier == "pro" && Double($0.exp) > Date().timeIntervalSince1970 } ?? false }

    /// This Mac, as the server knows it: a fingerprint of its hardware number, never the number itself.
    static let device: String = {
        let e = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        defer { if e != 0 { IOObjectRelease(e) } }
        let id = e == 0 ? nil : IORegistryEntryCreateCFProperty(e, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
        let hash = SHA256.hash(data: Data(("focus|" + (id ?? Host.current().localizedName ?? "mac")).utf8))
        return String(hash.map { String(format: "%02x", $0) }.joined().prefix(40))
    }()

    // — the free days of Pro every new copy starts with —
    static func daysLeft(start: Date, days: Int, now: Date = Date()) -> Int {
        max(0, min(days, Int((start.addingTimeInterval(Double(days) * 86400).timeIntervalSince(now) / 86400).rounded(.up))))
    }
    /// When this Mac first opened a customer's copy. Kept in the Keychain too, so reinstalling doesn't start it again.
    static let trialStart: Date = {
        let ud = UserDefaults.standard, key = "focusProDaysFrom"
        let found = [ud.object(forKey: key) as? Double, Vault.get("pro-days-from").flatMap(Double.init)].compactMap { $0 }.min()
        let t = found ?? Date().timeIntervalSince1970
        if found == nil { Vault.set("pro-days-from", String(t)) }
        ud.set(t, forKey: key)
        return Date(timeIntervalSince1970: t)
    }()
    static var trialDaysLeft: Int { daysLeft(start: trialStart, days: Pricing.current?.trial_days ?? 14) }
    static var inTrial: Bool { !pro && trialDaysLeft > 0 }
}

/// The Keychain, for the two things that belong there: the sign-in token and the day the free Pro days began.
enum Vault {
    private static func query(_ name: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "com.labern.focus.account", kSecAttrAccount as String: name]
    }
    static func get(_ name: String) -> String? {
        var q = query(name); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    @discardableResult static func set(_ name: String, _ value: String?) -> Bool {
        SecItemDelete(query(name) as CFDictionary)
        guard let value else { return true }
        var q = query(name); q[kSecValueData as String] = Data(value.utf8); q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

/// Signing in, staying signed in, and keeping the licence fresh. Everything here runs on the main thread.
final class Account: ObservableObject {
    static let shared = Account()
    enum Step { case email, code }
    @Published var step = Step.email
    @Published var emailText = ""
    @Published var codeText = ""
    @Published var busy = false
    @Published var problem: String?
    @Published private(set) var email: String?                     // signed in as; nil when signed out
    @Published private(set) var grant: Licence.Grant?
    @Published private(set) var seatsFull = false                  // bought, but already on as many Macs as it covers
    private var token: String?
    private var lastAsk = Date.distantPast
    private var timer: Timer?

    static let api = URL(string: "https://paradoxica.co.uk/api/account/")!
    static let page = URL(string: "https://paradoxica.co.uk/focus/account/")!
    /// No cookies and no cache: the token is the only thing that identifies this Mac.
    private let web: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false; c.httpCookieAcceptPolicy = .never; c.timeoutIntervalForRequest = 20
        return URLSession(configuration: c)
    }()

    /// Called once when Focus starts for real.
    func start() {
        token = UserDefaults.standard.string(forKey: "accountEmail") == nil ? nil : Vault.get("token")   // never signed in: never asks the Keychain
        if token != nil {
            email = UserDefaults.standard.string(forKey: "accountEmail")
            grant = UserDefaults.standard.string(forKey: "focusLicence").flatMap { Licence.read($0, device: Licence.device) }
            refresh()
        }
        let t = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            guard let self, self.token != nil, !Licence.pro || Date().timeIntervalSince(self.lastAsk) > 20 * 3600 else { return }
            self.refresh()
        }
        RunLoop.main.add(t, forMode: .common); timer = t
        // Back from the browser: if Pro was just bought, it turns on without anything being pressed.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.token != nil, !Licence.pro, Date().timeIntervalSince(self.lastAsk) > 5 else { return }
            self.refresh()
        }
    }

    private func post(_ route: String, _ body: [String: Any], _ done: @escaping (Int, [String: Any]) -> Void) {
        var r = URLRequest(url: Self.api.appendingPathComponent(route)); r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        web.dataTask(with: r) { data, resp, error in
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let j = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            if status == 0 || status >= 500 { ferr(.accountFailed, "the account server did not answer \(route)", ["status": status, "error": error?.localizedDescription ?? ""]) }
            DispatchQueue.main.async { done(status, j) }
        }.resume()
    }
    private func say(_ status: Int, _ j: [String: Any]) -> String {
        guard status != 0 else { return "Focus can't reach the internet. Check your connection and try again." }
        let s = j["error"] as? String ?? "Something went wrong. Try again in a moment."
        return s.prefix(1).uppercased() + s.dropFirst() + (s.hasSuffix(".") ? "" : ".")
    }

    static func validEmail(_ s: String) -> Bool { s.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil }
    var typedEmail: String { emailText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    var typedCode: String { codeText.filter { $0.isASCII && $0.isNumber } }

    func sendCode() {
        guard !busy else { return }
        guard Self.validEmail(typedEmail) else { problem = "Enter a valid email address."; return }
        busy = true; problem = nil
        post("start", ["email": typedEmail]) { [self] status, j in
            busy = false
            if status == 200 { codeText = ""; step = .code } else { problem = say(status, j) }
        }
    }
    func signIn() {
        guard !busy else { return }
        guard typedCode.count == 6 else { problem = "Enter the 6-digit code from the email."; return }
        busy = true; problem = nil
        let body: [String: Any] = ["email": typedEmail, "code": typedCode, "client": "app", "device_id": Licence.device, "device_name": Host.current().localizedName ?? "Mac"]
        post("verify", body) { [self] status, j in
            busy = false
            guard status == 200, let t = j["token"] as? String else { problem = say(status, j); return }
            token = t; email = j["email"] as? String ?? typedEmail
            Vault.set("token", t); UserDefaults.standard.set(email, forKey: "accountEmail")
            step = .email; codeText = ""
            flog("account: signed in")
            refresh()
        }
    }
    /// Asks what this Mac may do now. No answer changes nothing: the licence already here keeps working.
    func refresh() {
        guard token != nil else { return }
        lastAsk = Date()
        post("licence", [:]) { [self] status, j in
            if status == 401 { forget(); return }                  // signed out from the account page, or on another Mac
            guard status == 200, let text = j["licence"] as? String else { return }
            guard let g = Licence.read(text, device: Licence.device) else { ferr(.accountFailed, "the licence did not check out"); return }
            seatsFull = j["seats"] as? String == "full"
            UserDefaults.standard.set(text, forKey: "focusLicence")
            if g.tier != grant?.tier { flog("account: \(g.tier)") }
            grant = g; changed()
        }
    }
    func signOut() { post("logout", [:]) { _, _ in }; forget() }
    private func forget() {
        token = nil; email = nil; grant = nil; seatsFull = false; step = .email; problem = nil
        Vault.set("token", nil)
        ["accountEmail", "focusLicence"].forEach { UserDefaults.standard.removeObject(forKey: $0) }
        changed()
    }
    private func changed() { desktop.model?.tierChanged() }
}

/// Sign In, and once signed in, the account: over the window, dressed as the plans are.
struct AccountPopup: View {
    @ObservedObject var m: DesktopModel
    @ObservedObject var a = Account.shared
    @FocusState private var typing: Bool
    var body: some View {
        ZStack {
            Color.black.opacity(Site.light ? 0.25 : 0.6).ignoresSafeArea().onTapGesture { m.accountShown = false }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(a.email == nil ? "Sign In" : "Your Account").font(Site.font(30, .medium)).tracking(-0.5).foregroundColor(Site.head)
                    Spacer()
                    Button { m.accountShown = false } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .medium)).foregroundColor(Site.low).frame(width: 28, height: 28).contentShape(Rectangle()) }
                        .buttonStyle(.plain).keyboardShortcut(.cancelAction)
                }
                PanelRule()
                if a.email != nil { account } else if a.step == .email { askEmail } else { askCode }
                if let p = a.problem { words(p).foregroundColor(Site.hazard).padding(.top, 12) }
            }
            .padding(28).frame(width: 460).fixedSize(horizontal: false, vertical: true)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Site.bg))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Site.line, lineWidth: 1))
            .shadow(color: .black.opacity(Site.light ? 0 : 0.6), radius: 30, y: 12)              // no shadows in Light
        }
        .onAppear { a.problem = nil; typing = true }
    }
    func words(_ s: String) -> Text { Text(s).font(Site.font(16)) }
    var askEmail: some View {
        VStack(alignment: .leading, spacing: 14) {
            words("We'll email you a 6-digit code. There's no password. If you've bought Pro, use the email you paid with.")
                .foregroundColor(Site.head).fixedSize(horizontal: false, vertical: true)
            field("you@example.com", $a.emailText) { a.sendCode() }
            HStack { Spacer(); solid(a.busy ? "Sending…" : "Send Code") { a.sendCode() } }
        }
    }
    var askCode: some View {
        VStack(alignment: .leading, spacing: 14) {
            words("If \(a.typedEmail) can receive email, a code is on its way. It works for 10 minutes.")
                .foregroundColor(Site.head).fixedSize(horizontal: false, vertical: true)
            field("6-digit code", $a.codeText) { a.signIn() }
            HStack {
                quiet("Use Another Email") { a.step = .email; a.problem = nil }
                Spacer()
                solid(a.busy ? "Signing In…" : "Sign In") { a.signIn() }
            }
        }
    }
    var account: some View {
        VStack(alignment: .leading, spacing: 14) {
            words(a.email ?? "").foregroundColor(Site.head)
            words(Licence.pro ? "Pro is on. Thank you for buying Focus."
                  : a.seatsFull ? "Pro is already on as many Macs as it covers. Sign one out on your account page, then come back here."
                  : "This account is on \(DesktopModel.freeName).")
                .foregroundColor(Site.muted).fixedSize(horizontal: false, vertical: true)
            HStack {
                quiet("Sign Out") { a.signOut() }
                Spacer()
                if Licence.pro || a.seatsFull { solid("Manage Account") { NSWorkspace.shared.open(Account.page) } }
                else { solid("See the Plans") { m.accountShown = false; m.openUpgrade() } }
            }
        }
    }
    func field(_ hint: String, _ text: Binding<String>, _ go: @escaping () -> Void) -> some View {
        TextField(hint, text: text).textFieldStyle(.plain).font(Site.font(18)).foregroundColor(Site.head)
            .focused($typing).onSubmit(go).disabled(a.busy)
            .padding(.horizontal, 12).frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Site.surface))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(typing ? Site.ink.opacity(0.6) : Site.line, lineWidth: 1))
    }
    func solid(_ title: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            Text(title).font(Site.font(15, .semibold)).fixedSize().foregroundColor(Site.paper).padding(.horizontal, 18).frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Site.ink)).contentShape(Rectangle())
        }.buttonStyle(PressStyle()).linkCursor().disabled(a.busy)
    }
    func quiet(_ title: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { Text(title).font(Site.font(15)).foregroundColor(Site.muted).frame(height: 38).contentShape(Rectangle()) }
            .buttonStyle(.plain).linkCursor().disabled(a.busy)
    }
}

/// `Focus --selftest-account`: the licence, the free days and what each unlocks. No network, no Keychain, nothing shown.
func accountSelfTest() -> Int32 {
    var failed: Int32 = 0
    func check(_ n: Int, _ name: String, _ ok: Bool, _ detail: String) { print("stress: \(ok ? "PASS" : "FAIL")  \(n). \(name) — \(detail)"); if !ok { failed += 1 } }
    // Written by the server's own PHP recipe, with a key made for tests.
    let key = "7pOk9m-NFrgZu5vrn_zN_NwUEuh_7moyTCqZoeDmcUg"
    let pro = "eyJ2IjoxLCJzdWIiOiIwMTIzNDU2Nzg5YWJjZGVmMDEyMzQ1NjciLCJlbWFpbCI6ImJ1eWVyQGV4YW1wbGUuY29tIiwidGllciI6InBybyIsInBsYW4iOiJvbmNlIiwiZGV2aWNlIjoidGVzdC1kZXZpY2UtMSIsImlhdCI6MTgwMDAwMDAwMCwiZXhwIjoxODAxMjA5NjAwfQ.zrMUsnVU86yWnmtuNVMe50NwnJdJ5gDQ3jSCCvrGl1sVKNLcRblnvkIriI3JafbukSLcUv9uY-DvLeoe-2lFDg"
    let basic = "eyJ2IjoxLCJzdWIiOiIwMTIzNDU2Nzg5YWJjZGVmMDEyMzQ1NjciLCJlbWFpbCI6ImJ1eWVyQGV4YW1wbGUuY29tIiwidGllciI6ImJhc2ljIiwicGxhbiI6bnVsbCwiZGV2aWNlIjoidGVzdC1kZXZpY2UtMSIsImlhdCI6MTgwMDAwMDAwMCwiZXhwIjoxODAxMjA5NjAwfQ.qxJW89b3Pm-C1RnmIiTrjL9he1pOZz8akcvnRsK5RRThRl-LZ3TY54SNRjw2z74wiJSBKhwk3_pagPIS8su9BQ"
    let then = Date(timeIntervalSince1970: 1_800_000_100), dev = "test-device-1"
    let g = Licence.read(pro, device: dev, now: then, key: key), b = Licence.read(basic, device: dev, now: then, key: key)
    check(301, "account: a licence the server signed is read", g?.tier == "pro" && g?.plan == "once" && g?.email == "buyer@example.com" && b?.tier == "basic", "pro: \(g?.tier ?? "nil"), basic: \(b?.tier ?? "nil")")
    let forged = basic.split(separator: ".")[0] + "." + pro.split(separator: ".")[1]
    let refused = [Licence.read(String(forged), device: dev, now: then, key: key), Licence.read(pro, device: "another-mac", now: then, key: key),
                   Licence.read(pro, device: dev, now: Date(timeIntervalSince1970: 1_801_209_601), key: key), Licence.read(pro, device: dev, now: then),
                   Licence.read("", device: dev, now: then, key: key), Licence.read("a.b", device: dev, now: then, key: key)].map { $0 == nil }
    check(302, "account: forged, copied to another Mac, run out, signed by another key, empty or nonsense: refused", refused.allSatisfy { $0 }, "\(refused)")
    let d = { (gone: Double) in Licence.daysLeft(start: then, days: 14, now: then.addingTimeInterval(gone * 86400)) }
    check(303, "account: 14 free days of Pro, counted down, never below 0", d(0) == 14 && d(0.5) == 14 && d(1) == 13 && d(13.9) == 1 && d(14) == 0 && d(40) == 0, "start \(d(0)), after 1: \(d(1)), 13.9: \(d(13.9)), 14: \(d(14))")
    let ud = UserDefaults.standard, saved = ["desktopViewAs", "focusTier", "focusPro"].map { ($0, ud.object(forKey: $0)) }
    ud.set("pro", forKey: "desktopViewAs"); ud.set("pro", forKey: "focusTier"); ud.set(true, forKey: "focusPro")
    Licence.forced = true
    let shut = DesktopModel.tier == .free && !DesktopModel.devTools
    Licence.forced = nil
    let mine = DesktopModel.tier == .pro && !DesktopModel.gated && DesktopModel.devTools
    saved.forEach { k, v in if let v { ud.set(v, forKey: k) } else { ud.removeObject(forKey: k) } }
    check(304, "account: in a customer's copy only a licence gives Pro; View As and the old settings do nothing", shut && mine, "customer's copy stays Basic: \(shut); development copy unchanged: \(mine)")
    check(305, "account: this Mac has a steady fingerprint the server accepts", Licence.device.count == 40 && Licence.device.allSatisfy { $0.isHexDigit }, "\(Licence.device.count) characters")
    check(306, "account: emails and codes are read as typed", Account.validEmail("a@b.co") && !Account.validEmail("a@b") && !Account.validEmail("a b@c.co"), "ok")
    return failed
}
