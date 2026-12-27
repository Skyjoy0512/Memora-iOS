import SwiftUI
import UIKit

/// The app's one back control: the hand-drawn 20pt left chevron in the native
/// glass circle. The interactive edge-swipe stays enabled for pushed screens.
struct MemoraBackToolbarButton: View {
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      dismiss()
    } label: {
      ToolbarIconGlyph(icon: .chevronLeft)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("戻る")
    .accessibilityIdentifier("BackButton")
  }
}

extension View {
  /// Replaces only the visible system back glyph while keeping the glass,
  /// navigation stack and left-edge pop gesture.
  func memoraBackButton(_ isEnabled: Bool = true) -> some View {
    modifier(MemoraBackButtonModifier(isEnabled: isEnabled))
  }
}

private struct MemoraBackButtonModifier: ViewModifier {
  var isEnabled: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    if isEnabled {
      content
        .navigationBarBackButtonHidden(true)
        .background { MemoraInteractivePopEnabler().accessibilityHidden(true) }
        .toolbar {
          ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
            MemoraBackToolbarButton()
          }
        }
    } else {
      content
    }
  }
}

/// SwiftUI hides the interactive pop gesture when it hides the system back
/// button. Reconnect the system edge gesture without replacing its recognizer:
/// a custom edge-pan would compete with the native pop, so the standard
/// gesture alone is enabled and gated to the top, settled screen.
private struct MemoraInteractivePopEnabler: UIViewControllerRepresentable {
  func makeCoordinator() -> Coordinator { Coordinator() }

  func makeUIViewController(context: Context) -> Coordinator { context.coordinator }

  func updateUIViewController(_ controller: Coordinator, context: Context) {
    controller.connect()
  }

  static func dismantleUIViewController(_ controller: Coordinator, coordinator: Coordinator) {
    coordinator.restore()
  }

  final class Coordinator: UIViewController, UIGestureRecognizerDelegate {
    private weak var navigation: UINavigationController?
    private weak var host: UIViewController?
    private weak var popGesture: UIGestureRecognizer?
    private weak var originalPopDelegate: UIGestureRecognizerDelegate?

    override func loadView() {
      let view = UIView()
      view.backgroundColor = .clear
      view.isUserInteractionEnabled = false
      self.view = view
    }

    override func didMove(toParent parent: UIViewController?) {
      super.didMove(toParent: parent)
      host = parent
      if parent == nil { restore() } else { connect() }
    }

    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      connect()
    }

    override func viewDidDisappear(_ animated: Bool) {
      super.viewDidDisappear(animated)
      restore()
    }

    func connect() {
      guard let navigation = parent?.navigationController ?? navigationController else { return }
      if self.navigation !== navigation {
        restore()
        self.navigation = navigation
      }
      guard let gesture = navigation.interactivePopGestureRecognizer else { return }
      popGesture = gesture
      if gesture.delegate !== self {
        originalPopDelegate = Self.underlyingDelegate(of: gesture.delegate)
        gesture.delegate = self
      }
      gesture.isEnabled = true
    }

    /// Pops back to the system delegate behind any nested screen coordinators.
    private static func underlyingDelegate(of delegate: UIGestureRecognizerDelegate?) -> UIGestureRecognizerDelegate? {
      guard let coordinator = delegate as? Coordinator else { return delegate }
      return coordinator.originalPopDelegate
    }

    /// Restores only what this coordinator still owns; a newer screen keeps its
    /// own delegate when it has already taken over.
    func restore() {
      guard let gesture = popGesture ?? navigation?.interactivePopGestureRecognizer,
            gesture.delegate === self else { return }
      gesture.delegate = originalPopDelegate
      originalPopDelegate = nil
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      guard let navigation, let host,
            navigation.viewControllers.count > 1,
            navigation.topViewController === host,
            navigation.transitionCoordinator == nil else { return false }
      return true
    }

    deinit {
      restore()
    }
  }
}
