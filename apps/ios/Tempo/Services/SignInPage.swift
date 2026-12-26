import AuthenticationServices
import TempoCore
import UIKit

/// Shows the sign-in page in the system's own browser sheet, which the app cannot look into.
@MainActor
final class SignInPage: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    /// The address the page ended on, or nil when the person closed it.
    func open(_ page: URL) async throws -> URL? {
        defer { session = nil }
        return try await withCheckedThrowingContinuation { done in
            let session = ASWebAuthenticationSession(url: page, callback: .customScheme(OAuthFlow.scheme)) { address, error in
                if let address {
                    done.resume(returning: address)
                } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    done.resume(returning: nil)
                } else {
                    done.resume(throwing: AccountProblem.unavailable)
                }
            }
            // Private, so signing out really is out and the next person on this phone is asked who they are.
            session.prefersEphemeralWebBrowserSession = true
            session.presentationContextProvider = self
            self.session = session
            // When it cannot start, iOS still calls the closure above with an error.
            session.start()
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes[0]
        return scene.keyWindow ?? ASPresentationAnchor(windowScene: scene)
    }
}
