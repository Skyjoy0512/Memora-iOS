import SwiftUI
import UIKit

/// Presents cloud consent above whatever sheet or screen is current, so the
/// first cloud action from inside another sheet can still ask before sending.
@MainActor
final class CloudAIConsentCoordinator {
  static let shared = CloudAIConsentCoordinator()

  private struct Pending {
    var request: CloudAIConsentRequest
    var continuations: [CheckedContinuation<Bool, Never>]
  }

  private var queue: [Pending] = []
  private var current: Pending?
  private var presentedHost: UIViewController?
  private var dismissDelegate: CloudAIConsentDismissDelegate?
  private var resolvesOnDismiss = false

  func ensureConsent(_ request: CloudAIConsentRequest) async -> Bool {
    guard UIApplication.shared.applicationState == .active else { return false }
    return await withCheckedContinuation { continuation in
      if var active = current, active.request.company == request.company {
        active.continuations.append(continuation)
        current = active
        return
      }
      if let index = queue.firstIndex(where: { $0.request.company == request.company }) {
        queue[index].continuations.append(continuation)
        return
      }
      queue.append(Pending(request: request, continuations: [continuation]))
      presentNextIfNeeded()
    }
  }

  private func presentNextIfNeeded() {
    guard current == nil, !queue.isEmpty else { return }
    let pending = queue.removeFirst()
    current = pending
    guard let top = Self.topViewController() else {
      finishPending(accepted: false)
      return
    }
    let screen = CloudAIConsentView(request: pending.request) { [weak self] accepted in
      self?.resolve(accepted: accepted)
    }
    .environment(\.locale, Locale(identifier: "ja_JP"))
    .tint(MemoraPalette.action)
    let host = UIHostingController(rootView: screen)
    host.overrideUserInterfaceStyle = AppearancePreference.stored.userInterfaceStyle
    host.view.backgroundColor = .clear
    host.modalPresentationStyle = .pageSheet
    if let sheet = host.sheetPresentationController {
      sheet.detents = [.large()]
      sheet.prefersGrabberVisible = true
    }
    let delegate = CloudAIConsentDismissDelegate { [weak self] in
      guard let self, self.resolvesOnDismiss else { return }
      self.resolve(accepted: false)
    }
    host.presentationController?.delegate = delegate
    dismissDelegate = delegate
    presentedHost = host
    resolvesOnDismiss = true
    top.present(host, animated: !UIAccessibility.isReduceMotionEnabled)
  }

  private func resolve(accepted: Bool) {
    guard current != nil else { return }
    resolvesOnDismiss = false
    dismissDelegate?.onDismiss = nil
    dismissDelegate = nil
    let host = presentedHost
    presentedHost = nil
    if let host, host.presentingViewController != nil {
      host.dismiss(animated: !UIAccessibility.isReduceMotionEnabled) { [weak self] in
        self?.finishPending(accepted: accepted)
      }
    } else {
      finishPending(accepted: accepted)
    }
  }

  private func finishPending(accepted: Bool) {
    guard let pending = current else {
      presentNextIfNeeded()
      return
    }
    current = nil
    for continuation in pending.continuations {
      continuation.resume(returning: accepted)
    }
    presentNextIfNeeded()
  }

  private static func topViewController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    guard let window = windows.first(where: \.isKeyWindow) ?? windows.first,
          var top = window.rootViewController else { return nil }
    while let next = top.presentedViewController, !next.isBeingDismissed {
      top = next
    }
    if let navigation = top as? UINavigationController,
       let visible = navigation.visibleViewController {
      top = visible
    } else if let tabs = top as? UITabBarController,
              let selected = tabs.selectedViewController {
      top = selected
    }
    while let next = top.presentedViewController, !next.isBeingDismissed {
      top = next
    }
    return top
  }
}

private final class CloudAIConsentDismissDelegate: NSObject, UIAdaptivePresentationControllerDelegate {
  var onDismiss: (() -> Void)?

  init(onDismiss: @escaping () -> Void) {
    self.onDismiss = onDismiss
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    onDismiss?()
  }
}
