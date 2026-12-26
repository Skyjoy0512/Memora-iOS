import SwiftUI

/// The single 12pt trailing arrow for menu rows and "show all" links. Record
/// rows never use it; native NavigationLink indicators stay hidden.
struct MemoraDisclosureArrow: View {
  @Environment(\.memoraRowIsPressed) private var isPressed
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Image(icon: .chevronRight, size: MemoraIconMetrics.accessory)
      .foregroundStyle(MemoraPalette.textSecondary)
      .offset(x: isPressed && !reduceMotion ? 5 : 0)
      .animation(reduceMotion ? nil : MemoraMotion.interactive, value: isPressed)
      .accessibilityHidden(true)
  }
}
