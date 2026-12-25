import SwiftUI

/// The single 12pt trailing arrow for menu rows and "show all" links. Record
/// rows never use it; native NavigationLink indicators stay hidden.
struct MemoraDisclosureArrow: View {
  var body: some View {
    Image(icon: .chevronRight, size: MemoraIconMetrics.accessory)
      .foregroundStyle(MemoraPalette.textSecondary)
      .accessibilityHidden(true)
  }
}
