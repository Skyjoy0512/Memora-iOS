import SwiftUI

/// The folder identity at the top of its workspace: its symbol, name (up to two
/// lines), counts and quiet activity line. It scrolls away with the content.
struct FolderWorkspaceHeader: View {
  var space: MemoraSpace
  var summary: FolderSummary
  var parentPath: String?
  var onNameVisibilityChange: (Bool) -> Void = { _ in }

  var body: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: .folder, size: 28)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 56, height: 56)
        .background(
          MemoraPalette.selection,
          in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(space.name)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("folder.workspace.headerTitle")
          .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
          } action: { _, visible in
            onNameVisibilityChange(visible)
          }
        Text(summary.countSummary)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        if let detail {
          Text(detail)
            .font(MemoraTypography.caption)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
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
