import SwiftUI

/// The one compact line a folder shows about its knowledge. It is present only
/// when there is something to say, so an ordinary folder keeps its simple header.
struct KnowledgeOverviewRow: View {
  /// Nil when the folder has records that can be read but no knowledge yet.
  var projection: KnowledgeProjection?
  var action: () -> Void

  private var label: String {
    projection?.compactLabel ?? "記録から整理"
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.sm) {
        Image(icon: .checklist, size: 17)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: 24)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 1) {
          Text("決定事項と未解決")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
          Text(label)
            .font(MemoraTypography.secondary.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
        }
        Spacer(minLength: MemoraSpacing.sm)
        Image(icon: .chevronRight, size: 12)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, MemoraSpacing.screen)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("決定事項と未解決事項。\(label)")
    .accessibilityHint("意思決定と未解決事項を開きます")
  }
}
