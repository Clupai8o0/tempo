import Foundation
import TempoCore

/// The only place the app uses the network, and Tempo's server is the only address it knows.
/// Nothing here runs until someone signs in.
struct ServerCaller: ServerCalling {
    /// Keeps no cookies and no copies of answers: a sign-in lives in the Keychain and nowhere else.
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForResource = 90
        return URLSession(configuration: config, delegate: StayPut(), delegateQueue: nil)
    }()

    static var server: TempoServer {
        #if DEBUG
        // `-server http://localhost:8000` for trying a server on this Mac.
        if let text = UserDefaults.standard.string(forKey: "server"), let url = URL(string: text) {
            return TempoServer(url)
        }
        #endif
        return .live
    }

    func send(_ request: URLRequest) async throws -> (status: Int, data: Data) {
        do {
            let (data, response) = try await Self.session.data(for: request)
            return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
        } catch let error as URLError {
            switch error.code {
            case .cancelled:
                throw CancellationError()
            case .timedOut, .badServerResponse, .secureConnectionFailed, .serverCertificateUntrusted:
                throw AccountProblem.unavailable
            default:
                throw AccountProblem.offline
            }
        }
    }

    /// The server never redirects an app call, so a redirect is not followed: it could carry the token somewhere else.
    private final class StayPut: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
        ) async -> URLRequest? {
            nil
        }
    }
}

/// Sends and fetches workouts for one signed-in person (docs/24).
struct ServerSync: SyncTransport {
    let account: AccountSession

    func pull(after: Int64, limit: Int) async throws -> SyncPage {
        let query = [URLQueryItem(name: "after", value: "\(after)"), URLQueryItem(name: "limit", value: "\(limit)")]
        return try read(try await account.send("GET", "api/sync", query: query))
    }

    func push(_ body: SyncPush) async throws -> SyncPushResult {
        try read(try await account.send("POST", "api/sync", json: try JSONEncoder().encode(body), timeout: 60))
    }

    private func read<Value: Decodable>(_ answer: (status: Int, data: Data)) throws -> Value {
        guard answer.status == 200 else {
            throw AccountProblem.unavailable
        }
        return try JSONDecoder().decode(Value.self, from: answer.data)
    }
}

extension AccountProblem {
    var words: String {
        switch self {
        case .signedOut:
            return "You are signed out. Sign in again to keep syncing."
        case .denied:
            return "You said no on the sign-in page, so nothing was connected."
        case .offline:
            return "You look offline. Your training is safe on this phone."
        case .otherAccount(let email):
            return "The training here belongs to \(email.isEmpty ? "another account" : email). Use that one, or add a person to this phone."
        case .keychain:
            return "This phone could not open its Keychain. Unlock it, then try again."
        case .unavailable:
            return "That did not go through. Try again in a minute."
        }
    }
}
