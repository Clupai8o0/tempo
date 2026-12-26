import CryptoKit
import Foundation

/// Where Tempo's server is, and what this app is called there (docs/24).
public struct TempoServer: Sendable, Hashable {
    public static let live = TempoServer(URL(string: "https://api.tempo.clupai.com")!)
    /// The built-in client of migration 0011. Being public it has no secret; PKCE is what protects a sign-in.
    public static let clientId = "tempo-ios"

    public let base: URL

    public init(_ base: URL) {
        self.base = base
    }

    /// What tokens are for. The server refuses any other value.
    public var resource: String { base.appending(path: "mcp").absoluteString }

    /// A form post, as OAuth wants it.
    func form(_ path: String, _ fields: KeyValuePairs<String, String>) -> URLRequest {
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(fields.map { "\(Self.escaped($0.key))=\(Self.escaped($0.value))" }.joined(separator: "&").utf8)
        return request
    }

    /// Only letters, digits and `-._~` go as they are, so no value can end its field or start another.
    static func escaped(_ text: String) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
    }
}

/// One sign-in: the page to open, the check on what comes back, and the request that trades the code for tokens.
/// Made fresh each time and used once. This file does no networking.
public struct OAuthFlow: Sendable {
    public static let scheme = "com.clupai.tempo"
    static let redirect = "com.clupai.tempo:/oauth/callback"
    static let scope = "workouts.read workouts.write"

    let server: TempoServer
    let state: String
    let verifier: String

    public init(server: TempoServer) {
        self.init(server: server, state: Self.random(), verifier: Self.random())
    }

    init(server: TempoServer, state: String, verifier: String) {
        self.server = server
        self.state = state
        self.verifier = verifier
    }

    public var page: URL {
        let fields: KeyValuePairs = [
            "response_type": "code", "client_id": TempoServer.clientId, "redirect_uri": Self.redirect, "scope": Self.scope, "state": state,
            "code_challenge": Self.challenge(verifier), "code_challenge_method": "S256", "resource": server.resource,
        ]
        var parts = URLComponents(url: server.base.appending(path: "oauth/authorize"), resolvingAgainstBaseURL: false)!
        parts.percentEncodedQuery = fields.map { "\($0.key)=\(TempoServer.escaped($0.value))" }.joined(separator: "&")
        return parts.url!
    }

    /// The code in the address the page ended on. An answer to some other sign-in is refused.
    public func code(from address: URL) throws(AccountProblem) -> String {
        guard let parts = URLComponents(url: address, resolvingAgainstBaseURL: false),
              parts.scheme?.lowercased() == Self.scheme, parts.path == "/oauth/callback" else {
            throw .unavailable
        }
        let items = parts.queryItems ?? []
        /// A field given twice is nobody's honest answer.
        func only(_ name: String) -> String? {
            let found = items.filter { $0.name == name }
            return found.count == 1 ? found[0].value : nil
        }
        guard only("state") == state else {
            throw .unavailable
        }
        if let error = only("error") {
            throw error == "access_denied" ? .denied : .unavailable
        }
        guard let code = only("code"), !code.isEmpty else {
            throw .unavailable
        }
        return code
    }

    func exchange(_ code: String) -> URLRequest {
        server.form("oauth/token", [
            "grant_type": "authorization_code", "code": code, "client_id": TempoServer.clientId, "redirect_uri": Self.redirect,
            "code_verifier": verifier, "resource": server.resource,
        ])
    }

    static func challenge(_ verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    /// 32 bytes from the system's secure generator.
    private static func random() -> String {
        var source = SystemRandomNumberGenerator()
        return base64URL(Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &source) }))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }
}
