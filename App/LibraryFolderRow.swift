import SwiftUI

/// A folder in list mode: its symbol tile, name and one line of counts and
/// latest activity, with a disclosure arrow on the trailing edge.
struct LibraryFolderRow: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var tone: MemoraTone
  var isSelecting = false
  var isSelected = false

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var pinArrived = false

  var body: some View {
    HStack(spacing: MemoraSpacing.md) {
      MemoraFavoriteMoment(isFavorite: folder.isFavorite == true) {
        FolderIconTile(symbol: folder.symbol, tileSize: 44, iconSize: 26, tone: tone)
        .accessibilityHidden(true)
      }
      textContent
      Spacer(minLength: 0)
      if folder.pinnedAt != nil {
        pinBadge
      }
      if isSelecting {
        if isSelected {
          Image(icon: .checkmarkCircleFill, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      } else {
        MemoraDisclosureArrow()
      }
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: MemoraSpacing.rowDetailedHeight)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "フォルダを開きます")
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .onAppear { pinArrived = folder.pinnedAt != nil || reduceMotion }
    .onChange(of: folder.pinnedAt) { _, pinned in
      guard pinned != nil, !reduceMotion else { pinArrived = true; return }
      pinArrived = false
      withAnimation(.easeOut(duration: 0.25)) { pinArrived = true }
    }
  }

  private var textContent: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(folder.name)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      Text(listDetail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var pinBadge: some View {
    Image(icon: .pin, size: MemoraIconMetrics.accessory)
      .foregroundStyle(MemoraPalette.textSecondary)
      .offset(x: pinArrived ? 0 : 10, y: pinArrived ? 0 : -34)
      .rotationEffect(.degrees(pinArrived ? 0 : 28))
      .accessibilityHidden(true)
  }

  /// Counts of the records inside and the latest activity day.
  private var listDetail: String {
    let total = summary.meetingCount + summary.sourceCount + summary.documentCount
    let count = total > 0 ? "ノート \(total)件" : summary.countSummary
    guard let latest = summary.latestActivity else { return count }
    return "\(count) · \(Self.recency(latest))"
  }

  private static func recency(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "今日" }
    if calendar.isDateInYesterday(date) { return "昨日" }
    return MemoraFormat.shortDate(date)
  }

  private var updateLabel: String? {
    summary.latestActivity.map { "\(MemoraFormat.shortDate($0))更新" }
  }

  /// The symbol stays hidden and the row reads the same name, counts, update
  /// and pin as the grid card so VoiceOver never loses folder context in list mode.
  private var accessibilityLabel: String {
    var parts = [folder.name, summary.countSummary]
    if let updateLabel { parts.append(updateLabel) }
    if folder.pinnedAt != nil { parts.append("ピン留め") }
    return parts.joined(separator: "、")
  }
}
