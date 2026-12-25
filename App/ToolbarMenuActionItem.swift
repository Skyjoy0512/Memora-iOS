import SwiftUI

/// Toolbar menu items keep a native Menu interaction; the circular glass is
/// drawn inside its label so the pop-up button remains directly tappable.
struct ToolbarMenuActionItem<Content: View>: ToolbarContent {
  var placement: ToolbarItemPlacement = .topBarTrailing
  @ViewBuilder var content: () -> Content

  var body: some ToolbarContent {
    if #available(iOS 26.0, *) {
      ToolbarItem(placement: placement) {
        content()
          .buttonStyle(.plain)
          .environment(\.memoraToolbarControlSize, MemoraIconMetrics.touchTarget)
      }
      .sharedBackgroundVisibility(.hidden)
    } else {
      ToolbarItem(placement: placement) {
        content()
          .environment(\.memoraToolbarControlSize, MemoraIconMetrics.slot)
      }
    }
  }
}
