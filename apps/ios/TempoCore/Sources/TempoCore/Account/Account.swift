import Foundation

/// The signed-in person, as the server knows them.
public struct Account: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public var email: String
    public var name: String?

    public init(id: String, email: String, name: String? = nil) {
        self.id = id
        self.email = email
        self.name = name
    }
}

/// Why something with an account did not work.
public enum AccountProblem: Error, Hashable, Sendable {
    /// There is no sign-in, or the server no longer accepts it.
    case signedOut
    /// The person said no on the sign-in page.
    case denied
    case offline
    /// The training here belongs to another account, with its email.
    case otherAccount(String)
    /// The phone could not keep or forget the sign-in.
    case keychain
    /// Anything that may work on a second try.
    case unavailable
}

/// The key to an account. Kept in the Keychain and nowhere else: never in the database, a log or an export.
public struct AccountTokens: Codable, Hashable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public var access: String
    public var refresh: String
    public var expiresAt: Date

    public init(access: String, refresh: String, expiresAt: Date) {
        self.access = access
        self.refresh = refresh
        self.expiresAt = expiresAt
    }

    /// So that printing one by mistake gives nothing away.
    public var description: String { "AccountTokens" }
    public var debugDescription: String { description }

    private struct Answer: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Double
    }

    private struct Refusal: Decodable {
        let error: String
    }

    /// Reads the token endpoint's answer. Only `invalid_grant` means the sign-in is over; anything else may pass.
    static func read(status: Int, data: Data, now: Date) throws(AccountProblem) -> AccountTokens {
        if status == 200, let answer = try? JSONDecoder().decode(Answer.self, from: data), !answer.access_token.isEmpty, !answer.refresh_token.isEmpty {
            return AccountTokens(access: answer.access_token, refresh: answer.refresh_token, expiresAt: now.addingTimeInterval(answer.expires_in))
        }
        if status == 400, (try? JSONDecoder().decode(Refusal.self, from: data))?.error == "invalid_grant" {
            throw .signedOut
        }
        throw .unavailable
    }
}

/// Sends one request to Tempo's server. Throws `AccountProblem.offline` when it never got an answer.
public protocol ServerCalling: Sendable {
    func send(_ request: URLRequest) async throws -> (status: Int, data: Data)
}

/// Where one profile's tokens are kept.
public protocol TokenVault: Sendable {
    /// Nil when there are none. Throws when they could not be read, which is not the same as being signed out.
    func load() throws -> AccountTokens?
    func save(_ tokens: AccountTokens) throws
    func clear() throws
}
