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
  @Environment(\.dismiss) private var dismiss
  var isEnabled: Bool

  @ViewBuilder
  func body(content: Content) -> some View {
    if isEnabled {
      content
        .navigationBarBackButtonHidden(true)
        .background {
          MemoraInteractivePopEnabler(onPop: { dismiss() }).accessibilityHidden(true)
        }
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
/// button. Reconnect the system recognizer on the settled top screen and keep
/// its original delegate, while a standard leading-edge screen pan covers
/// plain pushes where that recognizer stays silent.
private struct MemoraInteractivePopEnabler: UIViewControllerRepresentable {
  var onPop: () -> Void

  func makeCoordinator() -> Coordinator { Coordinator(onPop: onPop) }

  func makeUIViewController(context: Context) -> Coordinator { context.coordinator }

  func updateUIViewController(_ controller: Coordinator, context: Context) {
    controller.connect()
  }

  static func dismantleUIViewController(_ controller: Coordinator, coordinator: Coordinator) {
    coordinator.restore()
  }

  final class Coordinator: UIViewController, UIGestureRecognizerDelegate {
    private let onPop: () -> Void
    private weak var navigation: UINavigationController?
    private weak var host: UIViewController?
    private weak var popGesture: UIGestureRecognizer?
    private weak var originalPopDelegate: UIGestureRecognizerDelegate?
    private weak var edgePan: MemoraEdgeSwipeGesture?

    init(onPop: @escaping () -> Void) {
      self.onPop = onPop
      super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
      return nil
    }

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
      guard let host,
            let navigation = parent?.navigationController ?? navigationController else { return }
      if self.navigation !== navigation {
        restore()
        self.navigation = navigation
      }
      // A lower screen may redraw while another screen is on top (for example
      // after an appearance change); only the top screen owns the pop gesture.
      guard navigation.topViewController === host else { return }
      if let gesture = navigation.interactivePopGestureRecognizer {
        popGesture = gesture
        if gesture.delegate !== self {
          originalPopDelegate = Self.underlyingDelegate(of: gesture.delegate)
          gesture.delegate = self
        }
        gesture.isEnabled = true
      }
      if edgePan == nil, let target = navigation.view {
        let pan = MemoraEdgeSwipeGesture(target: self, action: #selector(handleEdgePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        pan.delegate = self
        target.addGestureRecognizer(pan)
        edgePan = pan
      }
    }

    /// Pops back to the system delegate behind any nested screen coordinators.
    private static func underlyingDelegate(of delegate: UIGestureRecognizerDelegate?) -> UIGestureRecognizerDelegate? {
      guard let coordinator = delegate as? Coordinator else { return delegate }
      return coordinator.originalPopDelegate
    }

    func restore() {
      if let edgePan { edgePan.view?.removeGestureRecognizer(edgePan) }
      edgePan = nil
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
      guard let edge = gestureRecognizer as? MemoraEdgeSwipeGesture else { return false }
      return edge.beganAtLeadingEdge()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
      return otherGestureRecognizer.view is UIScrollView
    }

    @objc private func handleEdgePan(_ pan: MemoraEdgeSwipeGesture) {
      guard pan.state == .ended else { return }
      let translation = pan.translationX
      let velocity = pan.velocityX
      guard let navigation, let host,
            navigation.viewControllers.count > 1,
            navigation.topViewController === host,
            navigation.transitionCoordinator == nil else { return }
      guard translation > 80 || (translation > 30 && velocity > 500) else { return }
      onPop()
    }

    deinit {
      restore()
    }
  }
}
