import SwiftUI

/// A compact identity line at the top of a folder workspace: its contents
/// summary and the latest activity (with the parent location when nested),
/// without cover artwork.
struct FolderWorkspaceSummaryRow: View {
  var space: MemoraSpace
  var summary: FolderSummary
  var parentPath: String?

  var body: some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(summary.countSummary)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        if let detail {
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if space.pinnedAt != nil {
        Image(icon: .pin, size: MemoraIconMetrics.accessory)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityLabel("ピン留め")
      }
    }
    .padding(.top, MemoraSpacing.xs)
    .accessibilityElement(children: .combine)
  }

  private var detail: String? {
    var parts: [String] = []
    if let latest = summary.latestActivity {
      parts.append("\(MemoraFormat.shortDate(latest))更新")
    }
    if let parentPath, !parentPath.isEmpty {
      parts.append(parentPath)
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}
