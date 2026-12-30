import SwiftUI

/// The single list-row hairline. Callers decide whether a row is last; native
/// row separators stay hidden so this is the only separator implementation.
struct MemoraRowDivider: View {
  var leadingInset: CGFloat = 0
  /// Card dividers stop 16pt before the trailing card edge like MemoraForm.
  var trailingInset: CGFloat = 0

  var body: some View {
    Rectangle()
      .fill(MemoraPalette.border)
      .opacity(0.62)
      .frame(height: 1)
      .padding(.leading, leadingInset)
      .padding(.trailing, trailingInset)
      .accessibilityHidden(true)
  }
}
