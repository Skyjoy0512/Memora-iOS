import SwiftUI

struct SettingsLabel: View {
  var title: String
  var icon: MemoraIcon

  init(_ title: String, icon: MemoraIcon) {
    self.title = title
    self.icon = icon
  }

  var body: some View {
    SettingsLabelContent(title: title, icon: icon)
      .memoraFormRow()
  }
}

/// The unmeasured title row used inside `SettingsValue` so the combined title
/// and value row can apply the shared form-row rhythm once.
struct SettingsLabelContent: View {
  var title: String
  var icon: MemoraIcon

  var body: some View {
    HStack(spacing: MemoraSpacing.md) {
      SettingsIcon(icon: icon)
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}
