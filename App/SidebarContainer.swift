import SwiftUI

/// A drawer that slides the screen aside to reveal navigation beneath it.
///
/// The drawer keeps a single source of truth for how far it is open, so a drag,
/// a tap and a programmatic open can never disagree about where it sits. The
/// panel stays in the hierarchy at all times rather than being mounted and torn
/// down around the animation, which is what made the previous drawer drop
/// frames and occasionally strand itself half open.
struct SidebarContainer<Sidebar: View, Content: View>: View {
  /// Read only by the small pieces below. The two screens inside are built once
  /// and are not evaluated again while the drawer moves.
  var drawer: SidebarDrawerState
  /// Screens that own the leading edge — a pushed detail, another tab — opt out
  /// so the drawer never competes with their own back gesture.
  var isEnabled: Bool
  var onCloseAnimationCompleted: () -> Void = {}
  @ViewBuilder var sidebar: () -> Sidebar
  @ViewBuilder var content: () -> Content

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let width = proxy.size.width * 0.836

      ZStack(alignment: .leading) {
        // Always in the hierarchy so a programmatic open and a drag animate the
        // same way; the drawer alone decides whether it is seen or interactive.
        sidebar()
          .frame(width: width)
          .frame(maxHeight: .infinity, alignment: .top)
          .modifier(SidebarPanelPlacement(drawer: drawer, width: width, onEscape: { setOpen(false) }))

        content()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .modifier(SidebarSurfacePlacement(drawer: drawer, width: width,
            onClose: { setOpen(false) }, closeDrag: closeDrag(width: width),
            onClosed: onCloseAnimationCompleted))

        // Narrow enough to stay out of the way of content taps, matching the
        // edge the system itself reserves for a back swipe.
        SidebarEdge(drawer: drawer, isEnabled: isEnabled, drag: openDrag(width: width))
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .background {
      SidebarBackdrop(drawer: drawer, onClosed: { if reduceMotion { onCloseAnimationCompleted() } })
    }
    .onChange(of: isEnabled) { _, enabled in
      guard !enabled, drawer.isOpen else { return }
      setOpen(false)
    }
  }

  private func openDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard !drawer.isOpen, isEnabled else { return }
        // A mostly vertical swipe belongs to the list underneath. Once locked,
        // the drawer keeps ignoring that touch instead of grabbing it later.
        let axis = SidebarDrawerMotion.axis(translation: value.translation, locked: drawer.axis)
        if drawer.axis == .undecided { drawer.axis = axis }
        guard axis == .horizontal else { return }
        let next = SidebarDrawerMotion.offset(isOpen: false, translation: value.translation.width, width: width)
        if next != drawer.translation { drawer.translation = next }
      }
      .onEnded { value in
        guard drawer.axis == .horizontal else {
          drawer.axis = .undecided
          drawer.translation = 0
          return
        }
        settle(value, width: width, wasOpen: false)
      }
  }

  private func closeDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard drawer.isOpen else { return }
        let axis = SidebarDrawerMotion.axis(translation: value.translation, locked: drawer.axis)
        if drawer.axis == .undecided { drawer.axis = axis }
        guard axis == .horizontal else { return }
        let next = SidebarDrawerMotion.offset(isOpen: true, translation: value.translation.width, width: width)
        if next != drawer.translation { drawer.translation = next }
      }
      .onEnded { value in
        guard drawer.axis == .horizontal else {
          drawer.axis = .undecided
          drawer.translation = 0
          return
        }
        settle(value, width: width, wasOpen: true)
      }
  }

  private func settle(_ value: DragGesture.Value, width: CGFloat, wasOpen: Bool) {
    let shouldOpen = SidebarDrawerMotion.shouldOpen(
      wasOpen: wasOpen,
      translation: value.translation.width,
      predictedTranslation: value.predictedEndTranslation.width,
      width: width
    )
    if shouldOpen != wasOpen { InteractionFeedback.shared.send(.selection) }
    slide(to: shouldOpen, width: width, velocity: value.velocity.width)
  }

  private func setOpen(_ open: Bool) {
    slide(to: open)
  }

  private func slide(to open: Bool, width: CGFloat? = nil, velocity: CGFloat = 0) {
    let animation: Animation? = reduceMotion ? nil : drawerAnimation(width: width, velocity: velocity)
    withAnimation(animation) {
      drawer.translation = 0
      drawer.axis = .undecided
      drawer.isOpen = open
    }
  }

  private func drawerAnimation(width: CGFloat?, velocity: CGFloat) -> Animation {
    guard let width, velocity != 0 else { return MemoraMotion.drawer }
    return .interpolatingSpring(
      duration: MemoraMotion.Duration.drawer,
      bounce: 0.06,
      initialVelocity: SidebarDrawerMotion.springVelocity(for: velocity, width: width)
    )
  }
}

/// How far the drawer is out. Only the views that move with it read this.
@MainActor
@Observable
final class SidebarDrawerState {
  var isOpen = false
  var translation: CGFloat = 0
  @ObservationIgnored var axis: SidebarDrawerMotion.Axis = .undecided

  func offset(width: CGFloat) -> CGFloat {
    SidebarDrawerMotion.offset(isOpen: isOpen, translation: translation, width: width)
  }

  func progress(width: CGFloat) -> CGFloat { width > 0 ? offset(width: width) / width : 0 }
}

private struct SidebarPanelPlacement: ViewModifier {
  var drawer: SidebarDrawerState
  var width: CGFloat
  var onEscape: () -> Void

  func body(content: Content) -> some View {
    let progress = drawer.progress(width: width)
    content
      // Keep the mounted panel outside the viewport while closed so
      // hosting views cannot expose controls at their old positions.
      .offset(x: -(1 - progress) * width)
      .allowsHitTesting(drawer.isOpen)
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isModal)
      .accessibilityAction(.escape, onEscape)
      .accessibilityHidden(!drawer.isOpen)
  }
}

private struct SidebarSurfacePlacement<Drag: Gesture>: ViewModifier {
  var drawer: SidebarDrawerState
  var width: CGFloat
  var onClose: () -> Void
  var closeDrag: Drag
  var onClosed: () -> Void

  func body(content: Content) -> some View {
    let offset = drawer.offset(width: width)
    let isMoved = drawer.isOpen || offset > 0
    content
      .accessibilityHidden(drawer.isOpen)
      .overlay {
        if isMoved {
          // A light wash, not a blur: the pushed-aside screen stays readable
          // behind the drawer. It also catches the tap or drag that closes it.
          Button(action: onClose) {
            Rectangle()
              .fill(MemoraPalette.background.opacity(0.45))
              .frame(maxWidth: .infinity, maxHeight: .infinity)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("メニューを閉じる")
          .accessibilityHidden(!drawer.isOpen)
          .gesture(closeDrag)
          .allowsHitTesting(drawer.isOpen)
        }
      }
      // The rounded corners and the shadow are painted over the edge. Masking or
      // shadowing the screen itself draws all of it, glass included, a second
      // time for every frame of the slide.
      .overlay(alignment: .leading) {
        if isMoved {
          SidebarCornerCover()
            .fill(MemoraPalette.secondaryBackground, style: FillStyle(eoFill: true))
            .overlay(alignment: .leading) {
              LinearGradient(colors: [.black.opacity(0), .black.opacity(0.07)], startPoint: .leading, endPoint: .trailing)
                .frame(width: MemoraSpacing.md)
                .offset(x: -MemoraSpacing.md)
            }
            .frame(width: SidebarCornerCover.radius)
            .ignoresSafeArea(.container)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
      .modifier(SidebarSlideEffect(offset: offset, onClosed: onClosed))
  }
}

/// The two pieces outside the rounded leading corners of the moved screen.
private struct SidebarCornerCover: Shape {
  static let radius: CGFloat = 44

  func path(in rect: CGRect) -> Path {
    var path = Path(rect)
    path.addPath(Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: rect.width * 3, height: rect.height),
                      cornerRadius: Self.radius, style: .continuous).intersection(Path(rect)))
    return path
  }
}

private struct SidebarEdge<Drag: Gesture>: View {
  var drawer: SidebarDrawerState
  var isEnabled: Bool
  var drag: Drag

  var body: some View {
    if isEnabled && !drawer.isOpen {
      Color.clear
        .frame(width: 16)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(drag)
        .accessibilityHidden(true)
    }
  }
}

private struct SidebarBackdrop: View {
  var drawer: SidebarDrawerState
  var onClosed: () -> Void

  var body: some View {
    (drawer.isOpen ? MemoraPalette.secondaryBackground : MemoraPalette.background)
      .ignoresSafeArea(.container)
      .onChange(of: drawer.isOpen) { _, open in
        if !open { onClosed() }
      }
  }
}

extension EnvironmentValues {
  @Entry var revealMemoraSidebar: MemoraSidebarAction? = nil
}
