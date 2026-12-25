import SwiftUI

/// An empty part of a screen that still has other content: one quiet line, no
/// drawing. A whole empty screen uses `MemoraEmptyState(illustration:)`.
struct MemoraEmptyNote: View {
  var text: LocalizedStringKey

  init(_ text: LocalizedStringKey) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}
