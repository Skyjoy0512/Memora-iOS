import SwiftUI

/// One compact line for a meeting, a saved source or a generated page. The
/// type is carried by its icon and kind label, never by a separate section, so
/// a folder can hold every kind in one list.
struct LibraryEntryRow: View {
  var entry: LibraryEntry
  var folderName: String?
  var showsFolder = true
  var reservesSelectionSpace = false
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
      : AnyLayout(HStackLayout(alignment: .center, spacing: MemoraSpacing.md))
    layout {
      Image(icon: entry.icon, size: 18)
        .frame(width: ProjectLayout.iconSide, height: 24)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(entry.title)
          .font(MemoraTypography.body.weight(.medium))
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Text(metadata)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .fixedSize(horizontal: false, vertical: true)
          if reservesSelectionSpace || isSelecting {
            Image(icon: isSelected ? .checkmarkCircleFill : .circle, size: 17)
              .frame(width: ProjectLayout.iconSide, height: 20)
              .opacity(isSelecting ? 1 : 0)
              .accessibilityHidden(true)
          }
        }
        if entry.needsAttention, case .meeting(let meeting) = entry {
          MeetingStatusLabel(status: meeting.status)
        }
        if let sharedBy {
          SharedOwnerBadge(ownerName: sharedBy)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(minHeight: 56, alignment: .center)
    .fixedSize(horizontal: false, vertical: true)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "開きます")
  }

  /// Meeting time, length and folder — the facts that tell two meetings of the
  /// same series apart. The summary itself stays in the document.
  private var metadata: String {
    var parts: [String] = []
    switch entry {
    case .meeting(let meeting):
      parts.append(MemoraFormat.meetingDate(meeting.createdAt))
      if meeting.duration > 0 { parts.append(MemoraFormat.durationLabel(meeting.duration)) }
    case .source, .document:
      parts.append(MemoraFormat.shortDate(entry.date))
      parts.append(entry.kindLabel)
    }
    if showsFolder, let folderName, !folderName.isEmpty {
      parts.append(folderName)
    }
    return parts.joined(separator: " · ")
  }
}
