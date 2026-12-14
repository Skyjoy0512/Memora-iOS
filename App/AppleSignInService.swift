import AuthenticationServices
import UIKit

struct AppleAccountIdentity: Sendable {
  var userID: String
  var email: String?
  var displayName: String?
}

@MainActor
final class AppleSignInService: NSObject {
  private var continuation: CheckedContinuation<AppleAccountIdentity, Error>?
  private var controller: ASAuthorizationController?

  func signIn() async throws -> AppleAccountIdentity {
    try await withCheckedThrowingContinuation { continuation in
      self.continuation = continuation
      let request = ASAuthorizationAppleIDProvider().createRequest()
      request.requestedScopes = [.fullName, .email]
      let controller = ASAuthorizationController(authorizationRequests: [request])
      controller.delegate = self
      controller.presentationContextProvider = self
      self.controller = controller
      controller.performRequests()
    }
  }

  private func finish(_ result: Result<AppleAccountIdentity, Error>) {
    controller = nil
    let continuation = continuation
    self.continuation = nil
    continuation?.resume(with: result)
  }
}

extension AppleSignInService: ASAuthorizationControllerDelegate {
  func authorizationController(controller: ASAuthorizationController,
                               didCompleteWithAuthorization authorization: ASAuthorization) {
    guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
      finish(.failure(AppleSignInError.invalidCredential))
      return
    }
    let name = credential.fullName.flatMap { components in
      let formatter = PersonNameComponentsFormatter()
      let value = formatter.string(from: components)
      return value.isEmpty ? nil : value
    }
    finish(.success(AppleAccountIdentity(
      userID: credential.user,
      email: credential.email,
      displayName: name
    )))
  }

  func authorizationController(controller: ASAuthorizationController,
                               didCompleteWithError error: Error) {
    if let error = error as? ASAuthorizationError, error.code == .canceled {
      finish(.failure(AppleSignInError.cancelled))
    } else {
      finish(.failure(error))
    }
  }
}

extension AppleSignInService: ASAuthorizationControllerPresentationContextProviding {
  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    guard let scene = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .first else {
      preconditionFailure("Apple sign-in requires an active window scene")
    }
    return scene.windows.first { $0.isKeyWindow }
      ?? ASPresentationAnchor(windowScene: scene)
  }
}

enum AppleSignInError: LocalizedError {
  case cancelled
  case invalidCredential

  var errorDescription: String? {
    switch self {
    case .cancelled: "Appleサインインをキャンセルしました。"
    case .invalidCredential: "Appleから受け取った認証情報を読み取れませんでした。"
    }
  }
}
