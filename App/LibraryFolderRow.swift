import SwiftUI

/// A folder in list mode: its monochrome cover, name, counts and latest
/// content date share one flat row on the canvas.
struct LibraryFolderRow: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var isSelecting = false
  var isSelected = false

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          HStack(spacing: MemoraSpacing.sm) {
            cover
            Spacer(minLength: 0)
            selectionIndicator
            pinBadge
            if !isSelecting { chevron }
          }
          textContent
        }
      } else {
        HStack(spacing: MemoraSpacing.md) {
          cover
          textContent
          Spacer(minLength: 0)
          selectionIndicator
          pinBadge
          if !isSelecting { chevron }
        }
      }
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

  private var cover: some View {
    MemoraProjectCover(
      projectID: folder.id,
      width: typeSize.isAccessibilitySize ? 64 : 52,
      height: typeSize.isAccessibilitySize ? 36 : 30,
      coverStyle: folder.coverStyle
    )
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

  private var accessibilityLabel: String {
    var parts = [folder.name, summary.countSummary]
    if let updateLabel { parts.append(updateLabel) }
    if folder.pinnedAt != nil { parts.append("ピン留め") }
    return parts.joined(separator: "、")
  }
}
