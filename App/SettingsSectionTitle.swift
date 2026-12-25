import SwiftUI

/// The quiet 15 pt heading that separates groups in Settings.
struct SettingsSectionTitle: View {
  var title: LocalizedStringKey

  init(_ title: LocalizedStringKey) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textSecondary)
      .accessibilityAddTraits(.isHeader)
  }
}
