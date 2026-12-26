import SwiftUI

/// Toolbar menu items keep a native Menu interaction and leave the glass to
/// the toolbar's shared background, so the 44pt circle matches other actions.
struct ToolbarMenuActionItem<Content: View>: ToolbarContent {
  var placement: ToolbarItemPlacement = .topBarTrailing
  @ViewBuilder var content: () -> Content

  var body: some ToolbarContent {
    if #available(iOS 26.0, *) {
      ToolbarItem(placement: placement) {
        content()
          .buttonStyle(.plain)
          .environment(\.memoraToolbarControlSize, MemoraIconMetrics.touchTarget)
          .frame(width: MemoraIconMetrics.touchTarget, height: MemoraIconMetrics.touchTarget)
      }
    } else {
      ToolbarItem(placement: placement) {
        content()
          .environment(\.memoraToolbarControlSize, MemoraIconMetrics.slot)
      }
    }
  }
}
