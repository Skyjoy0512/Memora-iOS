import SwiftUI

struct ToolbarActionItem<Content: View>: ToolbarContent {
  var usesSystemBackground = true
  var placement: ToolbarItemPlacement = .topBarTrailing
  /// One capsule holds several adjacent controls instead of one circle each.
  var grouped = false
  @ViewBuilder var content: () -> Content

  var body: some ToolbarContent {
    if #available(iOS 26.0, *), !usesSystemBackground {
      ToolbarItem(placement: placement) {
        group {
          content()
        }
        .buttonStyle(.plain)
        .environment(\.memoraToolbarControlSize, MemoraIconMetrics.touchTarget)
        .frame(width: grouped ? nil : MemoraIconMetrics.touchTarget,
               height: MemoraIconMetrics.touchTarget)
        .memoraGlass(in: grouped ? AnyShape(Capsule()) : AnyShape(Circle()),
                     interactive: true, backed: false)
      }
      .sharedBackgroundVisibility(.hidden)
    } else {
      ToolbarItem(placement: placement) {
        group {
          content()
        }
        .environment(\.memoraToolbarControlSize, MemoraIconMetrics.slot)
      }
    }
  }

  @ViewBuilder
  private func group<Grouped: View>(@ViewBuilder _ content: () -> Grouped) -> some View {
    if grouped {
      HStack(spacing: 0) { content() }
    } else {
      content()
    }
  }
}

extension EnvironmentValues {
  // Native toolbars supply the remaining padding; custom platters set 44pt.
  @Entry var memoraToolbarControlSize: CGFloat = MemoraIconMetrics.slot
}
