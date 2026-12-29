import SwiftUI
import UIKit

/// Keeps the undo offer on one screen-wide layer above sheets, alerts and the
/// root controls. Only the toast itself receives touches; the rest of the
/// transparent window passes through to the screen below.
@MainActor
final class UndoToastWindowController {
  static let shared = UndoToastWindowController()

  private var window: UndoToastPassthroughWindow?
  private weak var model: MemoraModel?
  private var observers: [NSObjectProtocol] = []

  private init() {
    let center = NotificationCenter.default
    observers.append(center.addObserver(
      forName: UserDefaults.didChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      Task { @MainActor in self?.applyAppearance() }
    })
    for name in [UIApplication.willResignActiveNotification,
                 UIApplication.protectedDataWillBecomeUnavailableNotification] {
      observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
        Task { @MainActor in self?.setHiddenForPrivacy(true) }
      })
    }
    observers.append(center.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in
      Task { @MainActor in self?.setHiddenForPrivacy(false) }
    })
  }

  func attach(model: MemoraModel) {
    self.model = model
    if window != nil {
      applyAppearance()
      return
    }
    guard let scene = Self.activeWindowScene() else { return }
    let window = UndoToastPassthroughWindow(windowScene: scene)
    window.frame = scene.effectiveGeometry.coordinateSpace.bounds
    // Above sheets in the app window, below system alerts and confirmation
    // dialogs so their buttons are never covered by the undo offer.
    window.windowLevel = .alert - 1
    window.backgroundColor = .clear
    window.isOpaque = false
    let host = UIHostingController(
      rootView: UndoToastOverlayView()
        .environment(model)
        .environment(\.locale, Locale(identifier: "ja_JP"))
    )
    host.view.backgroundColor = .clear
    host.view.isOpaque = false
    window.rootViewController = host
    window.isHidden = UIApplication.shared.applicationState != .active
    self.window = window
    applyAppearance()
  }

  func applyAppearance() {
    guard let window else { return }
    window.overrideUserInterfaceStyle = AppearancePreference.stored.userInterfaceStyle
    window.rootViewController?.overrideUserInterfaceStyle = AppearancePreference.stored.userInterfaceStyle
  }

  /// The separate window must not appear above the app switcher cover or the
  /// lock screen. Hiding on resignation also keeps the record name out of the
  /// system's snapshot.
  private func setHiddenForPrivacy(_ hidden: Bool) {
    window?.isHidden = hidden
  }

  private static func activeWindowScene() -> UIWindowScene? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.first { $0.activationState == .foregroundActive }
      ?? scenes.first { $0.activationState == .foregroundInactive }
      ?? scenes.first
  }
}

extension AppearancePreference {
  /// Reads the saved choice without performing the first-launch migration.
  static var stored: AppearancePreference {
    guard let raw = UserDefaults.standard.string(forKey: "memora.appearance"),
          let preference = AppearancePreference(rawValue: raw) else { return .system }
    return preference
  }

  var userInterfaceStyle: UIUserInterfaceStyle {
    switch self {
    case .system: .unspecified
    case .light: .light
    case .dark: .dark
    }
  }
}

@MainActor
private final class UndoToastRegion {
  static let shared = UndoToastRegion()
  weak var view: UIView?

  var frame: CGRect? {
    guard let view, view.window != nil else { return nil }
    let frame = view.convert(view.bounds, to: nil)
    return frame.width > 0 && frame.height > 0 ? frame : nil
  }
}

private final class UndoToastPassthroughWindow: UIWindow {
  override var canBecomeKey: Bool { false }
  override var canBecomeFocused: Bool { false }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard let region = UndoToastRegion.shared.frame, region.contains(point) else { return nil }
    return super.hitTest(point, with: event)
  }
}

private struct UndoToastOverlayView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var keyboardOverlap: CGFloat = 0

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .bottom) {
        Color.clear
          .allowsHitTesting(false)
        if let undo = model.pendingUndo {
          UndoToast(action: undo)
            .id(undo.id)
            .background(UndoToastWindowFrameReader())
            .padding(.horizontal, MemoraSpacing.md)
            .padding(.bottom,
              max(model.bottomControlsHeight, keyboardOverlap > 0 ? keyboardOverlap : MemoraSpacing.xxl)
                + MemoraSpacing.sm)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
      .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let overlap = max(0, proxy.frame(in: .global).maxY - frame.minY)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { keyboardOverlap = overlap }
      }
      .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { keyboardOverlap = 0 }
      }
    }
    .ignoresSafeArea(.keyboard, edges: .bottom)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: model.pendingUndo?.id)
    .onChange(of: model.pendingUndo?.id) { _, id in
      if id == nil { UndoToastRegion.shared.view = nil }
    }
    .onAppear {
      if model.pendingUndo == nil { UndoToastRegion.shared.view = nil }
    }
  }
}

/// Tracks the current toast view so the overlay window can hit-test its live
/// bounds, including after the presentation transition settles.
private struct UndoToastWindowFrameReader: UIViewRepresentable {
  func makeUIView(context: Context) -> FrameView {
    let view = FrameView()
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    return view
  }

  func updateUIView(_ view: FrameView, context: Context) {
    view.registerIfNeeded()
  }

  final class FrameView: UIView {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      registerIfNeeded()
    }

    func registerIfNeeded() {
      if window != nil {
        UndoToastRegion.shared.view = self
      } else if UndoToastRegion.shared.view === self {
        UndoToastRegion.shared.view = nil
      }
    }
  }
}
