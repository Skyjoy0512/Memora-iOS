#if DEBUG
import SwiftUI

struct ReferenceTabsMenu: View {
  var menu: TabsMenu
  var style: TabsBar.Style
  var rows: [AnyView?]
  var bottomInset: CGFloat

  var body: some View {
    TabsMenuPanel(menu: menu, rows: rows, style: style, bottomInset: bottomInset)
  }
}

/// The upstream panel is designed for a bar at the very bottom of the screen.
/// Memora's bar sits above the home indicator, so the panel receives the
/// distance from the window bottom to the measured bar.
struct ReferenceTabsMenuOverlay: View {
  var menu: TabsMenu
  var style: TabsBar.Style
  var rows: [AnyView?]
  var barFrame: CGRect

  var body: some View {
    GeometryReader { proxy in
      let inset = max(0, proxy.frame(in: .global).maxY - barFrame.maxY)
      ReferenceTabsMenu(menu: menu, style: style, rows: rows, bottomInset: inset)
    }
    .ignoresSafeArea()
    .allowsHitTesting(menu.shown != nil)
  }
}

@MainActor
struct ReferenceTabsMenuRowList: View {
  var menu: TabsMenu
  var tab: RootTab
  var actions: [RootTabQuickAction]
  var onAction: (RootTabQuickAction) -> Void

  var body: some View {
    let index = RootTab.allCases.firstIndex(of: tab) ?? 0
    if menu.shown == index {
      VStack(spacing: 0) {
        ForEach(actions) { action in
          Button { onAction(action) } label: {
            Label {
              Text(action.title).font(.body)
            } icon: {
              Image(icon: action.icon)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
          }
          .accessibilityIdentifier("quickTabAction.\(action.rawValue)")
        }
      }
    }
  }
}

@MainActor
enum ReferenceTabsMenuRows {
  static func rows(
    menu: TabsMenu,
    quickActions: (RootTab) -> [RootTabQuickAction],
    onAction: @escaping (RootTabQuickAction) -> Void
  ) -> [AnyView?] {
    RootTab.allCases.map { tab -> AnyView? in
      let actions = quickActions(tab)
      guard !actions.isEmpty else { return nil }
      return AnyView(
        ReferenceTabsMenuRowList(menu: menu, tab: tab, actions: actions, onAction: onAction)
      )
    }
  }
}

#endif
