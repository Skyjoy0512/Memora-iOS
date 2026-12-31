import AuthenticationServices
import UIKit

/// Shows the ChatGPT sign-in page in the system's sign-in sheet. The answer
/// comes back to the loopback listener, so this only opens and closes it.
@MainActor
final class ChatGPTSignInBrowser {
  private var session: ASWebAuthenticationSession?
  private let presentation = Presentation()

  /// Returns whether the page opened. `onClose` runs when the person closes it.
  func open(_ url: URL, onClose: @escaping @MainActor () -> Void) -> Bool {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard let window = (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.keyWindow else {
      return false
    }
    presentation.anchor = window
    // The page never redirects to this scheme. It is required by the system
    // and only keeps other links from being taken for the answer.
    let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "memora-chatgpt") { [weak self] _, _ in
      Task { @MainActor in
        guard let self, self.session != nil else { return }
        self.session = nil
        onClose()
      }
    }
    session.presentationContextProvider = presentation
    self.session = session
    guard session.start() else {
      self.session = nil
      return false
    }
    return true
  }

  func close() {
    let open = session
    session = nil
    open?.cancel()
  }

  private final class Presentation: NSObject, ASWebAuthenticationPresentationContextProviding {
    var anchor: ASPresentationAnchor?

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
      guard let anchor else { fatalError("Sign-in started without a window") }
      return anchor
    }
  }
}
