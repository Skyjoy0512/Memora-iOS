import SwiftUI

/// Moves and fades the footer chrome from one small view per role so the root
/// tab tree never observes the per-frame collapse value.
struct RootTabCollapseChrome: ViewModifier {
  enum Role {
    case tabs
    case capture
    case composer
  }

  var state: RootTabScrollState
  var role: Role
  var isPresented = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    let progress = state.displayProgress(reduceMotion: reduceMotion)
    let collapsed = state.isCollapsed
    let shift = progress * RootTabBar.layoutHeight

    switch role {
    case .tabs:
      content
        .offset(y: reduceMotion ? 0 : shift)
        .opacity(reduceMotion ? (collapsed ? 0 : 1) : 1 - progress)
        .allowsHitTesting(!collapsed)
        .accessibilityHidden(collapsed)
        .animation(reduceMotion ? MemoraMotion.tabFade : nil, value: collapsed)
    case .capture:
      content
        .scaleEffect(reduceMotion ? 1 : 1 - progress * 0.12)
        .offset(y: reduceMotion ? 0 : shift)
        .opacity(reduceMotion ? (collapsed ? 0 : 1) : 1 - progress)
        .allowsHitTesting(!collapsed && isPresented)
        .accessibilityHidden(collapsed || !isPresented)
        .animation(reduceMotion ? MemoraMotion.tabFade : nil, value: collapsed)
    case .composer:
      content
        .offset(y: shift)
    }
  }
}
