import AuthenticationServices
import Foundation
import UIKit

/// Performs native Sign in with Apple and returns credential (idToken, fullName, email) or error.
/// Apple provides fullName and email only on first authorization.
@MainActor
final class AppleSignInCoordinator: NSObject {
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?

    func performSignIn(requestedScopes: [ASAuthorization.Scope] = [.fullName, .email]) async throws -> ASAuthorizationAppleIDCredential {
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = requestedScopes

        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>) in
            self.continuation = cont
            let controller = ASAuthorizationController(authorizationRequests: [request])
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }
}

extension AppleSignInCoordinator: ASAuthorizationControllerDelegate {
    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            Task { @MainActor in
                continuation?.resume(throwing: AppleSignInError.invalidCredential)
                continuation = nil
            }
            return
        }
        Task { @MainActor in
            continuation?.resume(returning: credential)
            continuation = nil
        }
    }

    nonisolated func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        Task { @MainActor in
            if (error as NSError).code == ASAuthorizationError.canceled.rawValue {
                continuation?.resume(throwing: AppleSignInError.userCanceled)
            } else {
                continuation?.resume(throwing: error)
            }
            continuation = nil
        }
    }
}

extension AppleSignInCoordinator: ASAuthorizationControllerPresentationContextProviding {
    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
                return UIWindow()
            }
            return window
        }
    }
}

enum AppleSignInError: LocalizedError {
    case invalidCredential
    case userCanceled

    var errorDescription: String? {
        switch self {
        case .invalidCredential: return "Invalid Apple sign-in credential"
        case .userCanceled: return "Sign in was canceled"
        }
    }
}
