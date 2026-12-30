import SwiftUI

/// One folder in the Library's two-column grid: the name large and calm on the
/// folder's own colour, its symbol below, and at most two counts.
struct LibraryFolderCard: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var tone: MemoraTone
  var isSelecting = false
  var isSelected = false
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .top, spacing: MemoraSpacing.xs) {
        Text(folder.name)
          .memoraCalmTitle(23)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .minimumScaleFactor(0.72)
          .multilineTextAlignment(.leading)
          .frame(maxWidth: .infinity, alignment: .leading)
        // The menu or the selection mark sits in this corner.
        Color.clear
          .frame(width: MemoraSpacing.xxl, height: MemoraSpacing.xxl)
          .overlay(alignment: .topTrailing) {
            if isSelecting { selectionMark }
          }
          .accessibilityHidden(true)
      }

      Spacer(minLength: MemoraSpacing.sm)

      HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
        MemoraFavoriteMoment(isFavorite: folder.isFavorite == true) {
          MemoraFolderGlyph(symbol: FolderIcon.resolve(folder.symbol).rawValue, size: 46)
            .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        VStack(alignment: .trailing, spacing: MemoraSpacing.xxs) {
          if folder.pinnedAt != nil {
            Image(icon: .pin, size: MemoraIconMetrics.accessory)
              .accessibilityHidden(true)
          }
          countLines
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
        .layoutPriority(1)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity,
           minHeight: typeSize.isAccessibilitySize ? 0 : 150,
           alignment: .topLeading)
    .memoraTone(tone)
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      if isSelecting && isSelected {
        RoundedRectangle(cornerRadius: MemoraRadius.card + MemoraSpacing.xs, style: .continuous)
          .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
          .padding(-MemoraSpacing.xs)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "フォルダを開きます")
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }

  private var updateLabel: String? {
    summary.latestActivity.map { "\(MemoraFormat.shortDate($0))更新" }
  }

  /// At most two short lines, one count on each. At smaller widths a line
  /// shrinks slightly rather than cutting off its number with an ellipsis.
  private var cardCounts: String {
    summary.cardCountSummary
      .components(separatedBy: " · ")
      .prefix(2)
      .joined(separator: "\n")
  }

  @ViewBuilder
  private var countLines: some View {
    if typeSize.isAccessibilitySize {
      Text(cardCounts)
        .multilineTextAlignment(.trailing)
        .fixedSize(horizontal: false, vertical: true)
    } else {
      let lines = cardCounts.components(separatedBy: "\n")
      VStack(alignment: .trailing, spacing: 0) {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          Text(line)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .allowsTightening(true)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }

  private var selectionMark: some View {
    Image(icon: isSelected ? .checkmarkCircleFill : .circle, size: MemoraIconMetrics.glyph + 2)
      .foregroundStyle(MemoraPalette.textPrimary)
  }

  private var accessibilityLabel: String {
    var parts = [folder.name, summary.countSummary]
    if let updateLabel { parts.append(updateLabel) }
    if folder.pinnedAt != nil { parts.append("ピン留め") }
    return parts.joined(separator: "、")
  }
}
