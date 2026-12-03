import Foundation
import SwiftData
import Observation
import AuthenticationServices
import UIKit
import Security

/// The Firebase project for Google sign-in and sync. Empty values hide sign-in; the app then stays local only.
/// These values are not secret (they name the project); the Firestore security rules protect the data.
/// Setup: docs/CLOUD-SYNC-SETUP.md. The website reads the same values from web/firebase-config.js.
enum CloudConfig {
    static let apiKey = "AIzaSyD-qr_L5ehKOdTGDTGJcd9JvhtZaBDiuts"
    static let projectId = "qepik-qurus"
    static let webClientId = "986078418325-7ue1c4cuh9u991t2rqgcls0bon67njop.apps.googleusercontent.com"

    /// Google sends the sign-in result to this page on the website, which hands it to the app.
    static let redirectURI = "https://anar14.github.io/budget-iphone-app/auth.html"
    static let callbackScheme = "qepikqurus"

    static var isOn: Bool { !apiKey.isEmpty && !projectId.isEmpty && !webClientId.isEmpty && !DemoData.isOn }
    static var database: String { "projects/\(projectId)/databases/(default)/documents" }
}

enum CloudError: Error {
    case cancelled, offline, badAnswer
    case http(Int, String)

    var text: String {
        switch self {
        case .cancelled: return ""
        case .offline: return L.t("cloud.offline")
        case .badAnswer: return L.t("cloud.signInFailed")
        case .http(_, let m): return m
        }
    }
}

/// Google sign-in and sync with the website and other devices.
/// The phone keeps its own database; after each change and every so often, this sends what changed
/// and fetches what changed elsewhere (Firebase Authentication and Cloud Firestore over their REST APIs).
@MainActor
@Observable
final class CloudSync {
    static let shared = CloudSync()

    struct Account: Codable, Equatable {
        var uid: String
        var email: String
        var name: String
    }

    enum Status: Equatable { case idle, busy, ok, offline, failed(String) }

    private(set) var account: Account?
    private(set) var status: Status = .idle
    private(set) var lastSync: Date?
    /// A message for the toast bar; RootView shows it and clears it.
    var message: String?

    /// Signing in to an account that already has data while this iPhone has data too: what to do with it.
    struct JoinQuestion: Equatable {
        /// This iPhone's data came from a different account, so it must never be added to this one.
        var otherAccount: Bool
    }
    enum JoinChoice { case useAccount, merge }
    /// Set while the person decides; nothing syncs until they answer.
    private(set) var joinQuestion: JoinQuestion?

    @ObservationIgnored private var idToken: String?
    @ObservationIgnored private var idTokenExpiry = Date.distantPast
    @ObservationIgnored private var running = false
    @ObservationIgnored private var runAgain = false
    @ObservationIgnored private var applying = false
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var authSession: ASWebAuthenticationSession?
    @ObservationIgnored private let anchor = AuthAnchor()
    @ObservationIgnored private var state = SyncState()
    @ObservationIgnored private var mergeApproved = false
    @ObservationIgnored private var replaceLocal = false

    /// The account this iPhone's data last synced with. Kept after sign-out so signing in to a
    /// different account never mixes the two.
    private var dataOwner: String? {
        get { UserDefaults.standard.string(forKey: "cloud.dataOwner") }
        set { UserDefaults.standard.set(newValue, forKey: "cloud.dataOwner") }
    }

    private init() {
        guard CloudConfig.isOn else { return }
        if let data = UserDefaults.standard.data(forKey: "cloud.account"), let a = try? JSONDecoder().decode(Account.self, from: data), Keychain.get("refresh") != nil {
            account = a
        }
        state = SyncState.load(for: account?.uid)
        lastSync = state.last
        NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: nil) { _ in
            MainActor.assumeIsolated { CloudSync.shared.dataChanged() }
        }
    }

    private var context: ModelContext { AppDatabase.shared.context }
    private var settings: AppSettings { AppSettings.shared }

    // MARK: When to sync

    func appBecameActive() {
        guard CloudConfig.isOn, account != nil else { return }
        schedule(after: 0.5)
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(90))
                if Task.isCancelled { break }
                await self?.sync()
            }
        }
    }

    func appWentToBackground() {
        ticker?.cancel(); ticker = nil
        guard CloudConfig.isOn, account != nil else { return }
        // A few seconds to send the last changes before iOS pauses the app.
        let task = UIApplication.shared.beginBackgroundTask(withName: "sync", expirationHandler: nil)
        Task {
            await self.sync()
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    func dataChanged() {
        guard CloudConfig.isOn, account != nil, !applying else { return }
        if running { runAgain = true } else { schedule(after: 2.5) }
    }

    private func schedule(after seconds: Double) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if Task.isCancelled { return }
            await self?.sync()
        }
    }

    // MARK: Sign in and out

    func signIn() async {
        guard CloudConfig.isOn else { return }
        do {
            let stateValue = Self.random(), nonce = Self.random()
            var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
            c.queryItems = [
                URLQueryItem(name: "client_id", value: CloudConfig.webClientId),
                URLQueryItem(name: "redirect_uri", value: CloudConfig.redirectURI),
                URLQueryItem(name: "response_type", value: "id_token"),
                URLQueryItem(name: "scope", value: "openid email profile"),
                URLQueryItem(name: "nonce", value: nonce),
                URLQueryItem(name: "state", value: stateValue + ".app"),
                URLQueryItem(name: "prompt", value: "select_account")
            ]
            guard let url = c.url else { throw CloudError.badAnswer }
            let callback = try await openGoogle(url)
            let items = URLComponents(string: "x://x?" + (callback.fragment ?? callback.query ?? ""))?.queryItems ?? []
            let value = { (name: String) in items.first { $0.name == name }?.value }
            if value("error") != nil { throw CloudError.cancelled }
            guard value("state") == stateValue + ".app", let token = value("id_token"),
                  Self.jwtClaims(token)["nonce"] as? String == nonce else { throw CloudError.badAnswer }
            try await finishSignIn(googleIDToken: token)
        } catch let e as CloudError {
            if case .cancelled = e { return }
            message = L.t("cloud.signInFailed")
        } catch {
            message = L.t("cloud.signInFailed")
        }
    }

    private func openGoogle(_ url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: CloudConfig.callbackScheme) { url, error in
                if let url { cont.resume(returning: url) } else { cont.resume(throwing: CloudError.cancelled) }
            }
            session.presentationContextProvider = anchor
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            if !session.start() { authSession = nil; cont.resume(throwing: CloudError.cancelled) }
        }
    }

    private func finishSignIn(googleIDToken token: String) async throws {
        let body: [String: Any] = [
            "postBody": "id_token=\(Self.formEscape(token))&providerId=google.com",
            "requestUri": CloudConfig.redirectURI,
            "returnSecureToken": true,
            "returnIdpCredential": true
        ]
        let any = try await Net.post(URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=\(CloudConfig.apiKey)")!, json: body)
        guard let j = any as? [String: Any], let uid = j["localId"] as? String, let refresh = j["refreshToken"] as? String,
              let id = j["idToken"] as? String else { throw CloudError.badAnswer }
        let a = Account(uid: uid, email: j["email"] as? String ?? "", name: j["displayName"] as? String ?? "")
        Keychain.set(refresh, for: "refresh")
        UserDefaults.standard.set(try? JSONEncoder().encode(a), forKey: "cloud.account")
        idToken = id
        idTokenExpiry = Date().addingTimeInterval(Double(j["expiresIn"] as? String ?? "3600") ?? 3600)
        account = a
        if state.uid != uid { state = SyncState(); state.uid = uid; state.save() }
        await sync(manual: true)
        appBecameActive()
    }

    /// After a backup is restored: join it with the account on the next sync instead of replacing the account.
    func relink() {
        guard CloudConfig.isOn, account != nil else { return }
        state.linked = false
        state.save()
        dataChanged()
    }

    /// The person's answer to `joinQuestion`; nil cancels and signs out.
    func answerJoin(_ choice: JoinChoice?) async {
        guard let q = joinQuestion else { return }
        joinQuestion = nil
        switch choice {
        case .useAccount?: replaceLocal = true
        case .merge? where !q.otherAccount: mergeApproved = true
        default: signOut(); return
        }
        await sync(manual: true)
        appBecameActive()
    }

    func signOut() {
        ticker?.cancel(); pending?.cancel()
        joinQuestion = nil; mergeApproved = false; replaceLocal = false
        account = nil; idToken = nil; status = .idle; lastSync = nil
        Keychain.set(nil, for: "refresh")
        UserDefaults.standard.removeObject(forKey: "cloud.account")
        state = SyncState(); state.save()
    }

    // MARK: Firebase over REST

    private func token() async throws -> String {
        if let idToken, Date() < idTokenExpiry.addingTimeInterval(-120) { return idToken }
        guard let refresh = Keychain.get("refresh") else { signOut(); throw CloudError.http(401, L.t("cloud.signInAgain")) }
        do {
            let any = try await Net.post(URL(string: "https://securetoken.googleapis.com/v1/token?key=\(CloudConfig.apiKey)")!,
                                         form: "grant_type=refresh_token&refresh_token=\(Self.formEscape(refresh))")
            guard let j = any as? [String: Any], let id = j["id_token"] as? String else { throw CloudError.badAnswer }
            if let r = j["refresh_token"] as? String, r != refresh { Keychain.set(r, for: "refresh") }
            idToken = id
            idTokenExpiry = Date().addingTimeInterval(Double(j["expires_in"] as? String ?? "3600") ?? 3600)
            return id
        } catch CloudError.http(let code, _) where code == 400 || code == 401 || code == 403 {
            // The sign-in was withdrawn (password changed, access removed): ask to sign in again.
            signOut()
            message = L.t("cloud.signInAgain")
            throw CloudError.http(code, L.t("cloud.signInAgain"))
        }
    }

    private func firestore(_ path: String, _ body: [String: Any]) async throws -> Any {
        let t = try await token()
        return try await Net.post(URL(string: "https://firestore.googleapis.com/v1/" + path)!, json: body, bearer: t)
    }

    struct Item {
        let cid: String
        let kind: String
        let text: String?
        let deleted: Bool
        let at: String
        let name: String

        var record: CloudRecord? {
            guard !deleted, let text, let data = text.data(using: .utf8),
                  let d = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            return CloudRecord(kind: kind, d: d)
        }
    }

    private func pull(since cursor: SyncState.Cursor?) async throws -> [Item] {
        guard let uid = account?.uid else { return [] }
        var items: [Item] = []
        var after: (at: String, name: String)?
        // Read two minutes back, in case a write from another device landed a little late.
        let from: String? = cursor.flatMap { c in
            Self.parseTime(c.at).map { Self.formatTime($0.addingTimeInterval(-120)) }
        }
        while true {
            var q: [String: Any] = [
                "from": [["collectionId": "items"]],
                "orderBy": [["field": ["fieldPath": "at"], "direction": "ASCENDING"], ["field": ["fieldPath": "__name__"], "direction": "ASCENDING"]],
                "limit": 500
            ]
            if let from { q["where"] = ["fieldFilter": ["field": ["fieldPath": "at"], "op": "GREATER_THAN_OR_EQUAL", "value": ["timestampValue": from]]] }
            if let after { q["startAt"] = ["values": [["timestampValue": after.at], ["referenceValue": after.name]], "before": false] }
            let res = try await firestore("\(CloudConfig.database)/users/\(uid):runQuery", ["structuredQuery": q])
            var n = 0
            for row in res as? [[String: Any]] ?? [] {
                guard let doc = row["document"] as? [String: Any], let name = doc["name"] as? String else { continue }
                n += 1
                let f = doc["fields"] as? [String: Any] ?? [:]
                func field(_ k: String, _ type: String) -> Any? { (f[k] as? [String: Any])?[type] }
                let at = field("at", "timestampValue") as? String ?? ""
                let cid = (name.split(separator: "/").last.map(String.init) ?? "").removingPercentEncoding ?? ""
                items.append(Item(cid: cid, kind: field("k", "stringValue") as? String ?? "", text: field("d", "stringValue") as? String,
                                  deleted: (field("x", "booleanValue") as? Bool) ?? false, at: at, name: name))
                after = (at, name)
            }
            if n < 500 { break }
        }
        return items
    }

    private struct Change { let cid: String; let kind: String; let d: [String: Any]?; let fingerprint: String? }

    private func push(_ changes: [Change]) async throws {
        guard let uid = account?.uid, !changes.isEmpty else { return }
        var i = 0
        while i < changes.count {
            let chunk = changes[i..<min(i + 400, changes.count)]
            let now = String(Int(Date().timeIntervalSince1970 * 1000))
            let writes: [[String: Any]] = chunk.map { c in
                var text = ""
                if let d = c.d, let data = try? JSONSerialization.data(withJSONObject: d, options: [.sortedKeys]) { text = String(decoding: data, as: UTF8.self) }
                return [
                    "update": [
                        "name": "\(CloudConfig.database)/users/\(uid)/items/\(c.cid)",
                        "fields": [
                            "k": ["stringValue": c.kind], "d": ["stringValue": text],
                            "u": ["integerValue": now], "x": ["booleanValue": c.d == nil]
                        ]
                    ],
                    "updateTransforms": [["fieldPath": "at", "setToServerValue": "REQUEST_TIME"]]
                ]
            }
            _ = try await firestore("\(CloudConfig.database):commit", ["writes": writes])
            i += 400
        }
    }

    // MARK: Syncing

    func sync(manual: Bool = false) async {
        guard CloudConfig.isOn, account != nil, joinQuestion == nil else { return }
        if running { runAgain = true; return }
        running = true
        status = .busy
        do {
            if let text = try await round(manual: manual) { message = text }
            status = .ok
            lastSync = state.last
        } catch let e as CloudError {
            switch e {
            case .offline: status = .offline
            default: status = account == nil ? .idle : .failed(e.text)
            }
        } catch {
            status = .failed(error.localizedDescription)
        }
        running = false
        if runAgain { runAgain = false; schedule(after: 1.5) }
    }

    private func saveContext() {
        applying = true
        try? context.save()
        applying = false
    }

    private func sortedByKind(_ items: [Item]) -> [Item] {
        items.filter { !$0.kind.isEmpty }.enumerated().sorted { a, b in
            let ka = CloudRecords.kindOrder[a.element.kind] ?? 9, kb = CloudRecords.kindOrder[b.element.kind] ?? 9
            return ka != kb ? ka < kb : a.offset < b.offset
        }.map(\.element)
    }

    /// One round: join the account the first time, otherwise send what changed here and fetch what changed elsewhere.
    private func round(manual: Bool) async throws -> String? {
        if !state.linked { return try await link(manual: manual) }
        if dataOwner != state.uid { dataOwner = state.uid }

        // 1. Send.
        let (mine, added) = CloudRecords.all(context, settings: settings)
        if added { saveContext() }
        var changes: [Change] = []
        for (cid, r) in mine {
            let fp = r.fingerprint
            if state.base[cid] != fp { changes.append(Change(cid: cid, kind: r.kind, d: r.d, fingerprint: fp)) }
        }
        let gone = state.base.keys.filter { mine[$0] == nil }
        if gone.count > 20 && gone.count > state.base.count / 2 {
            // Most things vanished at once: join the two sides again instead of deleting them from the account.
            state.linked = false; state.save()
            return try await link(manual: manual)
        }
        for cid in gone { changes.append(Change(cid: cid, kind: String(state.base[cid]?.split(separator: ":").first ?? ""), d: nil, fingerprint: nil)) }
        if !changes.isEmpty {
            try await push(changes)
            for c in changes {
                if let fp = c.fingerprint { state.base[c.cid] = fp; state.remote[c.cid] = fp }
                else { state.base[c.cid] = nil; state.remote[c.cid] = nil }
            }
            state.save()
        }

        // 2. Fetch.
        let items = try await pull(since: state.cursor)
        if let last = items.last { state.cursor = .init(at: last.at, name: last.name) }
        var lookup = CloudRecords.Lookup(context)
        var touched: [String] = []
        for it in sortedByKind(items) {
            if it.deleted {
                guard state.base[it.cid] != nil || state.remote[it.cid] != nil else { continue }
                CloudRecords.apply(cid: it.cid, kind: it.kind, d: nil, context, settings: settings, lookup: &lookup)
                state.base[it.cid] = nil; state.remote[it.cid] = nil
                touched.append(it.cid)
                continue
            }
            guard let r = it.record else { continue }
            let fp = r.fingerprint
            if state.remote[it.cid] == fp { continue }
            CloudRecords.apply(cid: it.cid, kind: it.kind, d: r.d, context, settings: settings, lookup: &lookup)
            state.remote[it.cid] = fp
            touched.append(it.cid)
        }
        if !touched.isEmpty {
            saveContext()
            let now = CloudRecords.all(context, settings: settings).records
            for cid in touched { if let r = now[cid] { state.base[cid] = r.fingerprint } }
            if lookup.touchedSubscriptions { NotificationService.rescheduleSubscriptions(context) }
        }
        state.last = Date()
        state.save()
        return nil
    }

    /// The first sync on this iPhone (or after a sign-out): take what the account has and add what only this iPhone has.
    private func link(manual: Bool) async throws -> String? {
        let remote = try await pull(since: nil)
        var live: [String: CloudRecord] = [:]
        for it in remote { if let r = it.record { live[it.cid] = r } }
        let accountHasData = live.values.contains { r in
            ["entry", "subscription", "goal"].contains(r.kind) || (r.kind == "wallet" && !CloudRecords.bool(r.d["hidden"]))
        }
        let replaced = replaceLocal
        if replaced {
            // "Use my account's data": this iPhone starts over with exactly what the account has.
            replaceLocal = false
            eraseLocal()
        } else if settings.onboardingDone && accountHasData && localHasData && dataOwner != account?.uid && !mergeApproved {
            // Never join two sets of data without asking, and never join two different accounts.
            joinQuestion = JoinQuestion(otherAccount: dataOwner != nil)
            return nil
        }
        mergeApproved = false
        let fresh = !settings.onboardingDone
        if fresh && !live.values.contains(where: { $0.kind == "wallet" && !CloudRecords.bool($0.d["hidden"]) }) {
            // A new iPhone and nothing in the account yet: wait until there is something to send.
            return manual ? L.t("cloud.empty") : nil
        }
        if !fresh { CloudRecords.matchLocal(context, settings: settings, live: live) }
        var lookup = CloudRecords.Lookup(context)
        for it in sortedByKind(remote) {
            if let r = it.record {
                CloudRecords.apply(cid: it.cid, kind: it.kind, d: r.d, context, settings: settings, lookup: &lookup)
            } else if it.deleted && !fresh {
                CloudRecords.apply(cid: it.cid, kind: it.kind, d: nil, context, settings: settings, lookup: &lookup)
            }
        }
        saveContext()
        if fresh { settings.onboardingDone = true }
        let (mine, _) = CloudRecords.all(context, settings: settings)
        saveContext()
        let up = mine.filter { live[$0.key] == nil }.map { Change(cid: $0.key, kind: $0.value.kind, d: $0.value.d, fingerprint: $0.value.fingerprint) }
        try await push(up)
        var s = SyncState()
        s.uid = account?.uid
        s.linked = true
        for (cid, r) in mine { s.base[cid] = r.fingerprint }
        for (cid, r) in live { s.remote[cid] = r.fingerprint }
        if let last = remote.last { s.cursor = .init(at: last.at, name: last.name) }
        s.last = Date()
        state = s
        state.save()
        dataOwner = account?.uid
        NotificationService.rescheduleSubscriptions(context)
        let added = up.filter { !($0.kind == "category" && $0.d?["key"] is String) && $0.kind != "settings" && $0.kind != "rules" }.count
        if fresh || replaced { return L.t("cloud.loaded") }
        return added > 0 ? L.t("cloud.merged", "\(added)") : L.t("cloud.signedIn")
    }

    /// Payments, subscriptions or goals on this iPhone.
    private var localHasData: Bool {
        ((try? context.fetchCount(FetchDescriptor<Entry>())) ?? 0) > 0
            || ((try? context.fetchCount(FetchDescriptor<Subscription>())) ?? 0) > 0
            || ((try? context.fetchCount(FetchDescriptor<SavingsGoal>())) ?? 0) > 0
    }

    /// Removes everything on this iPhone and puts back the built-in categories, like a new install,
    /// so the account's data can be loaded on its own.
    private func eraseLocal() {
        func wipe<T: PersistentModel>(_ t: T.Type) { for x in (try? context.fetch(FetchDescriptor<T>())) ?? [] { context.delete(x) } }
        wipe(Entry.self); wipe(Subscription.self); wipe(MerchantRule.self); wipe(SavingsGoal.self)
        wipe(Category.self); wipe(Wallet.self)
        saveContext()
        Seed.insertCategoriesIfNeeded(context)
    }

    // MARK: Helpers

    private static func random() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func formEscape(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func jwtClaims(_ token: String) -> [String: Any] {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return [:] }
        var b = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        guard let data = Data(base64Encoded: b), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return obj
    }

    private static func parseTime(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    private static func formatTime(_ d: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: d)
    }
}

/// What this iPhone remembers between syncs: a fingerprint of each record as last sent or received.
struct SyncState: Codable {
    struct Cursor: Codable { var at: String; var name: String }
    var uid: String?
    var linked = false
    var base: [String: String] = [:]
    var remote: [String: String] = [:]
    var cursor: Cursor?
    var last: Date?

    private static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("cloud-sync.json")
    }

    static func load(for uid: String?) -> SyncState {
        guard let uid, let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(SyncState.self, from: data), s.uid == uid else {
            var s = SyncState(); s.uid = uid; return s
        }
        return s
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { try? data.write(to: Self.url, options: .atomic) }
    }
}

/// Small JSON-over-HTTPS helper.
enum Net {
    static func post(_ url: URL, json: Any? = nil, form: String? = nil, bearer: String? = nil) async throws -> Any {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        if let form {
            req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            req.httpBody = Data(form.utf8)
        } else {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: json ?? [String: Any]())
        }
        if let bearer { req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: req) } catch { throw CloudError.offline }
        let obj = (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) ?? [String: Any]()
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            var text = "HTTP \(code)"
            if let e = (obj as? [String: Any])?["error"] {
                if let m = (e as? [String: Any])?["message"] as? String { text = m } else if let s = e as? String { text = s }
            }
            throw CloudError.http(code, text)
        }
        return obj
    }
}

/// The sign-in token is kept in the iPhone's keychain.
enum Keychain {
    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "qepik-qurus.cloud", kSecAttrAccount as String: key]
    }
    static func set(_ value: String?, for key: String) {
        SecItemDelete(query(key) as CFDictionary)
        guard let value else { return }
        var add = query(key)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
    static func get(_ key: String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

/// Where the Google sign-in sheet appears.
final class AuthAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            return windows.first(where: \.isKeyWindow) ?? windows.first ?? ASPresentationAnchor()
        }
    }
}
