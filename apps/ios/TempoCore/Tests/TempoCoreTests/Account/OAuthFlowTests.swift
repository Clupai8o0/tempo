import Foundation
import Testing
@testable import TempoCore

@Suite("Sign-in page")
struct OAuthFlowTests {
    private let flow = OAuthFlow(server: .live, state: "st&te=1", verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")

    private func fields(_ query: String?) -> [String: String] {
        var parts = URLComponents()
        parts.percentEncodedQuery = query
        return Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }

    @Test("The page asks for a code with the RFC 7636 challenge, bound to the server's resource")
    func page() {
        #expect(flow.page.absoluteString.hasPrefix("https://api.tempo.clupai.com/oauth/authorize?"))
        #expect(fields(flow.page.query(percentEncoded: true)) == [
            "response_type": "code", "client_id": "tempo-ios", "redirect_uri": "com.clupai.tempo:/oauth/callback",
            "scope": "workouts.read workouts.write", "state": "st&te=1", "code_challenge": "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
            "code_challenge_method": "S256", "resource": "https://api.tempo.clupai.com/mcp",
        ])
    }

    @Test("Every sign-in has its own state and verifier, long enough for the server")
    func fresh() {
        let made = (0..<50).map { _ in OAuthFlow(server: .live) }
        #expect(Set(made.map(\.state)).count == 50)
        #expect(Set(made.map(\.verifier)).count == 50)
        #expect(made.allSatisfy { $0.verifier.count == 43 && $0.state.count == 43 })
        #expect(made[0].state != made[0].verifier)
    }

    @Test("The code is taken only from an answer to this sign-in")
    func callback() throws {
        func code(_ text: String) throws -> String {
            try flow.code(from: URL(string: text)!)
        }
        #expect(try code("com.clupai.tempo:/oauth/callback?code=abc&state=st%26te%3D1") == "abc")
        #expect(throws: AccountProblem.denied) { try code("com.clupai.tempo:/oauth/callback?error=access_denied&state=st%26te%3D1") }
        for bad in [
            "com.clupai.tempo:/oauth/callback?code=abc", "com.clupai.tempo:/oauth/callback?code=abc&state=other",
            "com.clupai.tempo:/oauth/callback?code=abc&state=st%26te%3D1&state=other", "com.clupai.tempo:/oauth/callback?code=a&code=b&state=st%26te%3D1",
            "com.clupai.tempo:/oauth/callback?state=st%26te%3D1", "com.clupai.tempo:/oauth/callback?code=&state=st%26te%3D1",
            "com.clupai.tempo:/other?code=abc&state=st%26te%3D1", "https://evil.example/oauth/callback?code=abc&state=st%26te%3D1",
            "com.clupai.tempo:/oauth/callback?error=access_denied&state=other",
        ] {
            #expect(throws: AccountProblem.unavailable, "\(bad)") { try code(bad) }
        }
    }

    @Test("The code is traded with the verifier, in a body nothing can break out of")
    func exchange() throws {
        let request = flow.exchange("a+b&client_id=evil")
        #expect(request.url?.absoluteString == "https://api.tempo.clupai.com/oauth/token")
        #expect(request.httpMethod == "POST")
        #expect(fields(String(decoding: try #require(request.httpBody), as: UTF8.self)) == [
            "grant_type": "authorization_code", "code": "a+b&client_id=evil", "client_id": "tempo-ios",
            "redirect_uri": "com.clupai.tempo:/oauth/callback", "code_verifier": "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk",
            "resource": "https://api.tempo.clupai.com/mcp",
        ])
    }
}
