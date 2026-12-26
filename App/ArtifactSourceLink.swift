import SwiftUI

struct ArtifactSourceLink: View {
  var row: ArtifactSourceRow
  var open: () -> Void

  var body: some View {
    Button(action: open) {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        Image(icon: row.target.icon, size: 20)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(row.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Text(row.target.label + " · " + row.status)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        if row.canOpen { MemoraDisclosureArrow() }
      }
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!row.canOpen)
    .accessibilityElement(children: .combine)
    .accessibilityHint(row.canOpen ? "元の情報を開きます" : "")
  }
}
