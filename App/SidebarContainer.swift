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
  var onCloseAnimationCompleted: () -> Void = {}
  @ViewBuilder var sidebar: () -> Sidebar
  @ViewBuilder var content: () -> Content

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var dragTranslation: CGFloat = 0

  var body: some View {
    GeometryReader { proxy in
      let width = min(320, proxy.size.width * 0.82)
      let offset = resolvedOffset(width: width)
      let progress = width > 0 ? offset / width : 0

      ZStack(alignment: .leading) {
        content()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .overlay(alignment: .top) {
            // Keep scrolling text out of the status-bar strip, including the
            // part of the presenting screen visible above a sheet.
            MemoraPalette.background
              .frame(height: proxy.safeAreaInsets.top)
              .offset(y: -proxy.safeAreaInsets.top)
              .allowsHitTesting(false)
              .accessibilityHidden(true)
          }
          .accessibilityHidden(isOpen)
          .overlay {
            if isOpen || progress > 0 {
              // The wash sits over the whole screen; the sidebar is drawn above
              // it, so only the uncovered part is dimmed and catches a close tap.
              Button { setOpen(false) } label: {
                Rectangle()
                  .fill(MemoraPalette.background.opacity(0.4))
                  .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel("メニューを閉じる")
              .accessibilityHidden(!isOpen)
              .gesture(closeDrag(width: width))
              .allowsHitTesting(isOpen)
            }
          }

        // The panel is above the content and only slides itself. Translating
        // the whole tab surface cost a full-screen render on every frame, which
        // made the drawer feel heavy.
        sidebar()
          .frame(width: width)
          .frame(maxHeight: .infinity, alignment: .top)
          .offset(x: -(1 - progress) * width)
          .overlay(alignment: .trailing) {
            Rectangle()
              .fill(MemoraPalette.border.opacity(0.6))
              .frame(width: 0.5)
              .accessibilityHidden(true)
          }
          .allowsHitTesting(isOpen)
          .accessibilityElement(children: .contain)
          .accessibilityAddTraits(.isModal)
          .accessibilityAction(.escape) { setOpen(false) }
          .accessibilityHidden(!isOpen)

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
      MemoraPalette.secondaryBackground
        .ignoresSafeArea(.container)
    }
    .onChange(of: isEnabled) { _, enabled in
      guard !enabled, isOpen else { return }
      setOpen(false)
    }
  }

  private func resolvedOffset(width: CGFloat) -> CGFloat {
    min(max((isOpen ? width : 0) + dragTranslation, 0), width)
  }

  private func openDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard !isOpen, isEnabled else { return }
        // A mostly vertical swipe belongs to the list underneath.
        guard abs(value.translation.width) > abs(value.translation.height) else { return }
        dragTranslation = max(0, min(width, value.translation.width))
      }
      .onEnded { value in
        settle(value, width: width, wasOpen: false)
      }
  }

  private func closeDrag(width: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard isOpen else { return }
        dragTranslation = min(0, max(-width, value.translation.width))
      }
      .onEnded { value in
        settle(value, width: width, wasOpen: true)
      }
  }

  private func settle(_ value: DragGesture.Value, width: CGFloat, wasOpen: Bool) {
    let flick = value.predictedEndTranslation.width - value.translation.width
    let travelled = dragTranslation
    let shouldOpen = wasOpen
      ? !(travelled < -width / 3 || flick < -120)
      : (travelled > width / 3 || flick > 120)

    slide(to: shouldOpen)
  }

  private func setOpen(_ open: Bool) {
    slide(to: open)
  }

  private func slide(to open: Bool) {
    withAnimation(reduceMotion ? nil : MemoraMotion.drawer,
                  completionCriteria: .logicallyComplete) {
      dragTranslation = 0
      isOpen = open
    } completion: {
      if !open { onCloseAnimationCompleted() }
    }
  }
}

extension EnvironmentValues {
  @Entry var revealMemoraSidebar: MemoraSidebarAction? = nil
}
