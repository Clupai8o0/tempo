import Foundation

/// One profile's sign-in. Adds the token to every request and renews it when it runs out, one renewal at a time:
/// each refresh token works once, and using one twice makes the server end the sign-in (docs/05).
public actor AccountSession {
    public nonisolated let server: TempoServer
    private let caller: any ServerCalling
    private let vault: any TokenVault
    private let clock: @Sendable () -> Date
    private var tokens: AccountTokens?
    private var loaded = false
    private var renewal: Task<AccountTokens, any Error>?
    /// Goes up with every sign-in and sign-out, so a renewal that ends late never brings an old one back.
    private var era = 0

    public init(server: TempoServer, caller: any ServerCalling, vault: any TokenVault, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.server = server
        self.caller = caller
        self.vault = vault
        self.clock = clock
    }

    // MARK: Signing in and out

    /// Trades the code for tokens and asks whose they are. Nothing is kept yet: whether they belong here is decided first.
    public static func begin(
        _ flow: OAuthFlow, code: String, caller: any ServerCalling, now: Date = Date()
    ) async throws -> (account: Account, tokens: AccountTokens) {
        let answer = try await caller.send(flow.exchange(code))
        let tokens: AccountTokens
        do {
            tokens = try AccountTokens.read(status: answer.status, data: answer.data, now: now)
        } catch {
            // A code that ran out is a failed try, not a sign-in that ended.
            throw AccountProblem.unavailable
        }
        do {
            var request = URLRequest(url: flow.server.base.appending(path: "api/me"))
            request.setValue("Bearer \(tokens.access)", forHTTPHeaderField: "Authorization")
            let me = try await caller.send(request)
            guard me.status == 200, let account = try? JSONDecoder().decode(Account.self, from: me.data) else {
                throw AccountProblem.unavailable
            }
            return (Account(id: account.id.lowercased(), email: account.email, name: account.name), tokens)
        } catch {
            await revoke(tokens, server: flow.server, caller: caller)
            throw error
        }
    }

    /// Makes these the profile's tokens. Older ones are ended on the server.
    public func keep(_ new: AccountTokens) throws(AccountProblem) {
        let old = try? held()
        do {
            try vault.save(new)
        } catch {
            throw .keychain
        }
        era += 1
        renewal = nil
        tokens = new
        loaded = true
        if let old, old != new {
            let (server, caller) = (server, caller)
            Task {
                await Self.revoke(old, server: server, caller: caller)
            }
        }
    }

    /// Forgets the tokens at once, then tells the server, which may be out of reach. The task ends when that is done.
    @discardableResult
    public func signOut() throws(AccountProblem) -> Task<Void, Never> {
        _ = try? held()
        do {
            try vault.clear()
        } catch {
            throw .keychain
        }
        return end()
    }

    /// For a profile that no longer has an account: whoever uses it next must not find a sign-in here.
    /// Tokens the Keychain will not let go of are not used again, and the next start tries once more to clear them.
    @discardableResult
    public func forget() -> Task<Void, Never> {
        _ = try? held()
        try? vault.clear()
        return end()
    }

    private func end() -> Task<Void, Never> {
        let old = tokens
        era += 1
        tokens = nil
        loaded = true
        let running = renewal
        renewal = nil
        let (server, caller) = (server, caller)
        return Task {
            // A renewal on its way holds the only token that still works.
            if let last = await (try? running?.value) ?? old {
                await Self.revoke(last, server: server, caller: caller)
            }
        }
    }

    /// Ends tokens nobody will use. Failing is fine: they run out by themselves.
    public static func revoke(_ tokens: AccountTokens, server: TempoServer, caller: any ServerCalling) async {
        _ = try? await caller.send(server.form("oauth/revoke", ["token": tokens.refresh, "client_id": TempoServer.clientId]))
    }

    public var isSignedIn: Bool {
        (try? held()) != nil
    }

    // MARK: Requests

    /// Sends a request with the token on it. A refused token is renewed once and the request sent again.
    /// It belongs to the sign-in it started under: when that ends or is replaced, it is dropped with a `CancellationError`.
    public func send(
        _ method: String, _ path: String, query: [URLQueryItem] = [], json: Data? = nil, timeout: TimeInterval = 30
    ) async throws -> (status: Int, data: Data) {
        var url = server.base.appending(path: path)
        if !query.isEmpty {
            url.append(queryItems: query)
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method
        if let json {
            request.httpBody = json
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let mine = era
        let token = try await current(mine) { try await usable() }
        let first = try await current(mine) { try await caller.send(signed(request, token)) }
        guard first.status == 401 else {
            return first
        }
        let newer = try await current(mine) { try await renewed(from: token) }
        let second = try await current(mine) { try await caller.send(signed(request, newer)) }
        guard second.status != 401 else {
            throw AccountProblem.unavailable
        }
        return second
    }

    /// For tests that need to catch a renewal halfway.
    var isRenewing: Bool { renewal != nil }

    /// The answer, unless the sign-in changed while waiting for it.
    private func current<T: Sendable>(_ mine: Int, _ step: () async throws -> T) async throws -> T {
        let answer: T
        do {
            answer = try await step()
        } catch {
            throw mine == era ? error : CancellationError()
        }
        guard mine == era else {
            throw CancellationError()
        }
        return answer
    }

    private func signed(_ request: URLRequest, _ tokens: AccountTokens) -> URLRequest {
        var request = request
        request.setValue("Bearer \(tokens.access)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func held() throws -> AccountTokens? {
        if !loaded {
            tokens = try vault.load()
            loaded = true
        }
        return tokens
    }

    /// Tokens with at least a minute left.
    private func usable() async throws -> AccountTokens {
        let now: AccountTokens?
        do {
            now = try held()
        } catch {
            throw AccountProblem.keychain
        }
        guard let now else {
            throw AccountProblem.signedOut
        }
        return now.expiresAt.timeIntervalSince(clock()) > 60 ? now : try await renewed(from: now)
    }

    /// Newer tokens than `old`. Everyone who asks meanwhile gets the same ones.
    private func renewed(from old: AccountTokens) async throws -> AccountTokens {
        guard let tokens else {
            throw AccountProblem.signedOut
        }
        if tokens != old {
            return tokens
        }
        if let renewal {
            return try await renewal.value
        }
        let mine = era
        // Its own task: a screen that goes away must not stop a renewal halfway, or its answer would be lost.
        let task = Task {
            try await self.renew(old, era: mine)
        }
        renewal = task
        return try await task.value
    }

    private func renew(_ old: AccountTokens, era mine: Int) async throws -> AccountTokens {
        defer {
            if mine == era {
                renewal = nil
            }
        }
        let request = server.form("oauth/token", [
            "grant_type": "refresh_token", "refresh_token": old.refresh, "client_id": TempoServer.clientId, "resource": server.resource,
        ])
        let answer = try await caller.send(request)
        let new: AccountTokens
        do {
            new = try AccountTokens.read(status: answer.status, data: answer.data, now: clock())
        } catch {
            if error == .signedOut, mine == era {
                tokens = nil
                try? vault.clear()
            }
            throw error
        }
        if mine == era {
            tokens = new
            // Kept in memory even when the Keychain refuses, so this run goes on.
            try? vault.save(new)
        }
        return new
    }
}
