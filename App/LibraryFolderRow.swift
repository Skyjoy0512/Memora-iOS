import SwiftUI

/// A folder in list mode: its name, counts and latest content date share one
/// flat text-only row on the canvas.
struct LibraryFolderRow: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var isSelecting = false
  var isSelected = false

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    HStack(spacing: MemoraSpacing.md) {
      FolderIconTile(symbol: folder.symbol, tileSize: 44, iconSize: 28)
        .accessibilityHidden(true)
      textContent
      Spacer(minLength: 0)
      selectionIndicator
      pinBadge
      if !isSelecting { chevron }
    }
    .padding(.vertical, 12)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "フォルダを開きます")
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }

  @ViewBuilder
  private var selectionIndicator: some View {
    if isSelecting {
      Image(icon: isSelected ? .checkmarkCircleFill : .circle, size: 20)
        .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(MemoraPalette.textSecondary))
        .accessibilityHidden(true)
    }
  }

  private var textContent: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(folder.name)
        .font(MemoraTypography.body.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Text(summary.countSummary)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
      if let updateLabel {
        Text(updateLabel)
          .font(MemoraTypography.caption)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private var pinBadge: some View {
    if folder.pinnedAt != nil {
      Image(icon: .pin, size: 12)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
    }
  }

  private var chevron: some View {
    Image(icon: .chevronRight, size: 11)
      .foregroundStyle(MemoraPalette.textSecondary.opacity(0.7))
      .accessibilityHidden(true)
  }

  private var updateLabel: String? {
    summary.latestActivity.map { "\(MemoraFormat.shortDate($0))更新" }
  }

  /// The list row reads the folder name only; its symbol, counts and pin are
  /// visual context, not extra VoiceOver names.
  private var accessibilityLabel: String {
    folder.name
  }
}
