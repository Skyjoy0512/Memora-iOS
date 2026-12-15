import SwiftUI

/// A drawer that slides the screen aside to reveal navigation beneath it.
///
/// The drawer keeps a single source of truth for how far it is open, so a drag,
/// a tap and a programmatic open can never disagree about where it sits. The
/// panel stays in the hierarchy at all times rather than being mounted and torn
/// down around the animation, which is what made the previous drawer drop
/// frames and occasionally strand itself half open.
struct SidebarContainer<Sidebar: View, Content: View>: View {
  @Binding var isOpen: Bool
  /// Screens that own the leading edge — a pushed detail, another tab — opt out
  /// so the drawer never competes with their own back gesture.
  var isEnabled: Bool
  /// Ask AI's active flow backdrop and the record detail's system navigation
  /// material share the exact page canvas behind the status bar, so the opaque
  /// strip steps aside only while one of those surfaces owns the top edge.
  var protectsStatusBar = true
  var onCloseAnimationCompleted: () -> Void = {}
  @ViewBuilder var sidebar: () -> Sidebar
  @ViewBuilder var content: () -> Content

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dragTranslation: CGFloat = 0
  @State private var dragAxis: SidebarDrawerMotion.Axis = .undecided

  var body: some View {
    GeometryReader { proxy in
      let width = min(320, proxy.size.width * 0.745)
      let offset = resolvedOffset(width: width)
      let progress = width > 0 ? offset / width : 0

      ZStack(alignment: .leading) {
        // Always in the hierarchy so a programmatic open and a drag animate the
        // same way; `progress` alone decides whether it is seen or interactive.
        sidebar()
          .frame(width: width)
          .frame(maxHeight: .infinity, alignment: .top)
          // Keep the mounted panel outside the viewport while closed so
          // hosting views cannot expose controls at their old positions.
          .offset(x: -(1 - progress) * width)
          .opacity(progress)
          .allowsHitTesting(isOpen)
          .accessibilityElement(children: .contain)
          .accessibilityAddTraits(.isModal)
          .accessibilityAction(.escape) { setOpen(false) }
          .accessibilityHidden(!isOpen)

        content()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .overlay(alignment: .top) {
            if protectsStatusBar {
              // Keep scrolling text out of the status-bar strip, including the
              // part of the presenting screen visible above a sheet.
              MemoraPalette.background
                .frame(height: proxy.safeAreaInsets.top)
                .offset(y: -proxy.safeAreaInsets.top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
          }
          .accessibilityHidden(isOpen)
          .overlay {
            if isOpen || progress > 0 {
              // A light wash, not a blur: the pushed-aside screen stays readable
              // behind the drawer. It also catches the tap or drag that closes it.
              Button { setOpen(false) } label: {
                Rectangle()
                  .fill(MemoraPalette.background.opacity(0.45))
                  .frame(maxWidth: .infinity, maxHeight: .infinity)
                  .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel("メニューを閉じる")
              .accessibilityHidden(!isOpen)
              .gesture(closeDrag(width: width))
              .allowsHitTesting(isOpen)
            }
          }
          // Clip the closing overlay too, so it cannot fill the rounded corners.
          .mask {
            RoundedRectangle(cornerRadius: 56 * progress, style: .continuous)
              .ignoresSafeArea(.container)
          }
          .modifier(SidebarSlideEffect(offset: offset, onClosed: onCloseAnimationCompleted))
          .shadow(color: .black.opacity(0.08), radius: 8, x: -4)

        if isEnabled && !isOpen {
          // Narrow enough to stay out of the way of content taps, matching the
          // edge the system itself reserves for a back swipe.
          Color.clear
            .frame(width: 16)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(openDrag(width: width))
            .accessibilityHidden(true)
        }
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .background {
      (isOpen ? MemoraPalette.secondaryBackground : MemoraPalette.background)
        .ignoresSafeArea(.container)
    }
    .onChange(of: isEnabled) { _, enabled in
      guard !enabled, isOpen else { return }
      setOpen(false)
    }
    .onChange(of: isOpen) { _, open in
      if !open && reduceMotion { onCloseAnimationCompleted() }
    }
  }

  private func resolvedOffset(width: CGFloat) -> CGFloat {
    SidebarDrawerMotion.offset(isOpen: isOpen, translation: dragTranslation, width: width)
  }

  private func openDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard !isOpen, isEnabled else { return }
        // A mostly vertical swipe belongs to the list underneath. Once locked,
        // the drawer keeps ignoring that touch instead of grabbing it later.
        let axis = SidebarDrawerMotion.axis(translation: value.translation, locked: dragAxis)
        if dragAxis == .undecided { dragAxis = axis }
        guard axis == .horizontal else { return }
        let next = SidebarDrawerMotion.offset(isOpen: false, translation: value.translation.width, width: width)
        if next != dragTranslation { dragTranslation = next }
      }
      .onEnded { value in
        guard dragAxis == .horizontal else {
          dragAxis = .undecided
          dragTranslation = 0
          return
        }
        settle(value, width: width, wasOpen: false)
      }
  }

  private func closeDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard isOpen else { return }
        let axis = SidebarDrawerMotion.axis(translation: value.translation, locked: dragAxis)
        if dragAxis == .undecided { dragAxis = axis }
        guard axis == .horizontal else { return }
        let next = SidebarDrawerMotion.offset(isOpen: true, translation: value.translation.width, width: width)
        if next != dragTranslation { dragTranslation = next }
      }
      .onEnded { value in
        guard dragAxis == .horizontal else {
          dragAxis = .undecided
          dragTranslation = 0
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
      dragTranslation = 0
      dragAxis = .undecided
      isOpen = open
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

extension EnvironmentValues {
  @Entry var revealMemoraSidebar: MemoraSidebarAction? = nil
}
