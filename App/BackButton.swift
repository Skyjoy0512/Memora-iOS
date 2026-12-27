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
/// button. Reconnect the gesture and add a narrow left-edge pan fallback that
/// pops only when the drag starts at the edge and moves right.
private struct MemoraInteractivePopEnabler: UIViewControllerRepresentable {
  func makeCoordinator() -> Coordinator { Coordinator() }

  func makeUIViewController(context: Context) -> Coordinator { context.coordinator }

  func updateUIViewController(_ controller: Coordinator, context: Context) {
    controller.connect()
  }

  final class Coordinator: UIViewController, UIGestureRecognizerDelegate {
    private weak var navigation: UINavigationController?
    private weak var host: UIViewController?
    private var edgePan: UIPanGestureRecognizer?
    private var startedAtEdge = false

    override func loadView() {
      let view = UIView()
      view.backgroundColor = .clear
      view.isUserInteractionEnabled = false
      self.view = view
    }

    override func didMove(toParent parent: UIViewController?) {
      super.didMove(toParent: parent)
      host = parent
      connect()
    }

    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      connect()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
        self?.connect()
      }
    }

    func connect() {
      guard let navigation = parent?.navigationController ?? navigationController else { return }
      self.navigation = navigation
      if let gesture = navigation.interactivePopGestureRecognizer {
        gesture.isEnabled = true
        gesture.delegate = self
      }
      if edgePan == nil {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleEdgePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        pan.delegate = self
        navigation.view.addGestureRecognizer(pan)
        edgePan = pan
      }
    }

    @objc private func handleEdgePan(_ recognizer: UIPanGestureRecognizer) {
      guard let navigation, navigation.topViewController === host,
            navigation.viewControllers.count > 1 else { return }
      switch recognizer.state {
      case .began:
        let location = recognizer.location(in: navigation.view)
        let velocity = recognizer.velocity(in: navigation.view)
        startedAtEdge = location.x <= 30 && velocity.x >= -abs(velocity.y) * 0.5
      case .ended:
        guard startedAtEdge else { return }
        let translation = recognizer.translation(in: navigation.view)
        let velocity = recognizer.velocity(in: navigation.view)
        let horizontal = abs(translation.x) > abs(translation.y) * 1.4
        if horizontal, translation.x > 48 || velocity.x > 350 {
          navigation.popViewController(animated: true)
        }
      case .cancelled, .failed:
        startedAtEdge = false
      default:
        break
      }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      guard let navigation else { return false }
      if gestureRecognizer === edgePan {
        let location = gestureRecognizer.location(in: navigation.view)
        return navigation.viewControllers.count > 1 && location.x <= 30
      }
      return navigation.viewControllers.count > 1
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
      gestureRecognizer === edgePan || otherGestureRecognizer === edgePan
    }

    deinit {
      if let edgePan, let view = edgePan.view {
        view.removeGestureRecognizer(edgePan)
      }
    }
  }
}
