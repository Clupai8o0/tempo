import Foundation
import Synchronization
import Testing
@testable import TempoCore

/// A small stand-in for the server's token rules: each refresh token works once, and a second use ends the sign-in.
private final class FakeServer: ServerCalling {
    struct State {
        var access: Set<String> = []
        var refresh: String?
        var count = 0
        var renewals = 0
        var revoked: [String] = []
        var paths: [String] = []
        var offline = false
        var down = false
    }

    let state = Mutex(State())
    /// Holds a renewal until the test lets it go.
    let gate = Mutex<AsyncStream<Void>?>(nil)
    /// The same for a request with a token on it, and how many are being held.
    let requests = Mutex<AsyncStream<Void>?>(nil)
    let waiting = Mutex(0)

    func issue() -> AccountTokens {
        state.withLock { Self.issue(&$0) }
    }

    private static func issue(_ state: inout State) -> AccountTokens {
        state.count += 1
        state.access = ["access-\(state.count)"]
        state.refresh = "refresh-\(state.count)"
        return AccountTokens(access: "access-\(state.count)", refresh: "refresh-\(state.count)", expiresAt: Date(timeIntervalSince1970: 3600))
    }

    func send(_ request: URLRequest) async throws -> (status: Int, data: Data) {
        let path = request.url?.path ?? ""
        let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        if path == "/oauth/token", let gate = gate.withLock({ $0 }) {
            for await _ in gate {}
        }
        if path.hasPrefix("/api/"), let gate = requests.withLock({ $0 }) {
            waiting.withLock { $0 += 1 }
            for await _ in gate {}
        }
        return try state.withLock { state in
            state.paths.append(path)
            if state.offline {
                throw AccountProblem.offline
            }
            switch path {
            case "/oauth/token":
                if state.down {
                    return (503, Data())
                }
                if body.contains("grant_type=authorization_code") {
                    return Self.answer(Self.issue(&state))
                }
                state.renewals += 1
                guard let refresh = state.refresh, body.contains("refresh_token=\(refresh)&") else {
                    state.refresh = nil
                    state.access = []
                    return (400, Data(#"{"error": "invalid_grant", "error_description": "used"}"#.utf8))
                }
                return Self.answer(Self.issue(&state))
            case "/oauth/revoke":
                state.revoked.append(body)
                return (200, Data())
            default:
                let token = request.value(forHTTPHeaderField: "Authorization")?.replacing("Bearer ", with: "") ?? ""
                guard state.access.contains(token) else {
                    return (401, Data())
                }
                return (200, Data(#"{"id": "0B9A6A53-52D9-4B0F-9F53-2B7C7B6E1F00", "email": "a@example.com", "name": null, "unit_pref": "kg"}"#.utf8))
            }
        }
    }

    private static func answer(_ tokens: AccountTokens) -> (Int, Data) {
        (200, Data(#"{"access_token": "\#(tokens.access)", "refresh_token": "\#(tokens.refresh)", "token_type": "Bearer", "expires_in": 3600, "scope": "x"}"#.utf8))
    }
}

private final class FakeVault: TokenVault {
    struct Broken: Error {}
    let kept = Mutex<AccountTokens?>(nil)
    let broken = Mutex(false)

    init(_ tokens: AccountTokens? = nil) {
        kept.withLock { $0 = tokens }
    }

    private func check() throws {
        if broken.withLock({ $0 }) {
            throw Broken()
        }
    }

    func load() throws -> AccountTokens? {
        try check()
        return kept.withLock { $0 }
    }

    func save(_ tokens: AccountTokens) throws {
        try check()
        kept.withLock { $0 = tokens }
    }

    func clear() throws {
        try check()
        kept.withLock { $0 = nil }
    }
}

@Suite("Account session")
struct AccountSessionTests {
    private let server = FakeServer()

    private func session(_ vault: FakeVault, at seconds: Double = 0) -> AccountSession {
        AccountSession(server: .live, caller: server, vault: vault) { Date(timeIntervalSince1970: seconds) }
    }

    @Test("Signing in gives the account and its tokens, and keeps nothing by itself")
    func begin() async throws {
        let (account, tokens) = try await AccountSession.begin(OAuthFlow(server: .live), code: "c", caller: server, now: Date(timeIntervalSince1970: 0))
        #expect(account == Account(id: "0b9a6a53-52d9-4b0f-9f53-2b7c7b6e1f00", email: "a@example.com"))
        #expect(tokens.expiresAt == Date(timeIntervalSince1970: 3600))
        let vault = FakeVault()
        let session = session(vault)
        #expect(await !session.isSignedIn)
        await #expect(throws: AccountProblem.signedOut) { try await session.send("GET", "api/sync") }
        try await session.keep(tokens)
        #expect(vault.kept.withLock { $0 } == tokens)
        #expect(try await session.send("GET", "api/sync").status == 200)
    }

    @Test("Twenty requests with a token that ran out make one renewal")
    func oneRenewal() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault, at: 3590)
        try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<20 {
                group.addTask { try await session.send("GET", "api/sync").status }
            }
            for try await status in group {
                #expect(status == 200)
            }
        }
        #expect(server.state.withLock { $0.renewals } == 1)
        #expect(vault.kept.withLock { $0?.refresh } == "refresh-2")
    }

    @Test("A token refused early is renewed and the request goes again")
    func refused() async throws {
        let session = session(FakeVault(server.issue()))
        server.state.withLock { $0.access = [] }
        #expect(try await session.send("GET", "api/sync").status == 200)
        #expect(server.state.withLock { $0.renewals } == 1)
    }

    @Test("Only the server's no ends a sign-in; no signal and a broken server do not")
    func trouble() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault, at: 4000)
        server.state.withLock { $0.offline = true }
        await #expect(throws: AccountProblem.offline) { try await session.send("GET", "api/sync") }
        server.state.withLock { ($0.offline, $0.down) = (false, true) }
        await #expect(throws: AccountProblem.unavailable) { try await session.send("GET", "api/sync") }
        #expect(await session.isSignedIn)
        server.state.withLock { ($0.down, $0.refresh) = (false, nil) }
        await #expect(throws: AccountProblem.signedOut) { try await session.send("GET", "api/sync") }
        #expect(await !session.isSignedIn)
        #expect(vault.kept.withLock { $0 } == nil)
    }

    @Test("A Keychain that cannot be read is not a sign-out")
    func locked() async throws {
        let vault = FakeVault(server.issue())
        vault.broken.withLock { $0 = true }
        let session = session(vault)
        await #expect(throws: AccountProblem.keychain) { try await session.send("GET", "api/sync") }
        await #expect(throws: AccountProblem.keychain) { try await session.signOut() }
        vault.broken.withLock { $0 = false }
        #expect(try await session.send("GET", "api/sync").status == 200)
    }

    @Test("Signing out forgets at once, works offline, and tells the server when it can")
    func signOut() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault)
        await (try session.signOut()).value
        #expect(vault.kept.withLock { $0 } == nil)
        #expect(server.state.withLock { $0.revoked } == ["token=refresh-1&client_id=tempo-ios"])
        try await session.keep(server.issue())
        server.state.withLock { $0.offline = true }
        await (try session.signOut()).value
        #expect(vault.kept.withLock { $0 } == nil)
        #expect(await !session.isSignedIn)
    }

    @Test("Signing out during a renewal ends the new token too, and never brings it back")
    func signOutDuringRenewal() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault, at: 4000)
        let (stream, open) = AsyncStream<Void>.makeStream()
        server.gate.withLock { $0 = stream }
        let request = Task { try await session.send("GET", "api/sync") }
        while await !session.isRenewing {
            await Task.yield()
        }
        let ended = try await session.signOut()
        open.finish()
        await ended.value
        await #expect(throws: CancellationError.self) { try await request.value }
        #expect(vault.kept.withLock { $0 } == nil)
        #expect(await !session.isSignedIn)
        #expect(server.state.withLock { $0.revoked } == ["token=refresh-2&client_id=tempo-ios"])
        #expect(server.state.withLock { !$0.paths.contains("/api/sync") })
    }

    @Test("What one account was sending never goes out under the next one")
    func replacedWhileSending() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault)
        let (stream, open) = AsyncStream<Void>.makeStream()
        server.requests.withLock { $0 = stream }
        let request = Task { try await session.send("POST", "api/sync", json: Data("mine".utf8)) }
        while server.waiting.withLock({ $0 }) == 0 {
            await Task.yield()
        }
        // Someone else's tokens, and the first ones no longer work: the answer on its way is a 401.
        try await session.keep(server.issue())
        server.requests.withLock { $0 = nil }
        open.finish()
        await #expect(throws: CancellationError.self) { try await request.value }
        #expect(server.state.withLock { $0.paths.filter { $0 == "/api/sync" }.count } == 1)
        #expect(try await session.send("GET", "api/sync").status == 200)
    }

    @Test("A profile without an account keeps no sign-in, even when the Keychain will not clear")
    func forget() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault)
        #expect(await session.isSignedIn)
        vault.broken.withLock { $0 = true }
        await session.forget().value
        #expect(await !session.isSignedIn)
        await #expect(throws: AccountProblem.signedOut) { try await session.send("GET", "api/sync") }
        #expect(server.state.withLock { $0.revoked } == ["token=refresh-1&client_id=tempo-ios"])
        vault.broken.withLock { $0 = false }
        await self.session(vault).forget().value
        #expect(vault.kept.withLock { $0 } == nil)
    }

    @Test("Leaving the screen does not stop a renewal")
    func cancelled() async throws {
        let vault = FakeVault(server.issue())
        let session = session(vault, at: 4000)
        let (stream, open) = AsyncStream<Void>.makeStream()
        server.gate.withLock { $0 = stream }
        let request = Task { try await session.send("GET", "api/sync") }
        while await !session.isRenewing {
            await Task.yield()
        }
        request.cancel()
        open.finish()
        _ = await request.result
        #expect(vault.kept.withLock { $0?.refresh } == "refresh-2")
    }

    @Test("Printing tokens gives nothing away")
    func quiet() {
        let tokens = AccountTokens(access: "secret-a", refresh: "secret-r", expiresAt: Date())
        #expect(!"\(tokens) \(String(reflecting: tokens)) \(String(describing: Optional(tokens)))".contains("secret"))
    }
}
