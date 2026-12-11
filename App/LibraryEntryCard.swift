import SwiftUI

/// The file card used by Home, a folder's file list and the Library's search
/// results. The title leads, the type is a quiet tile, and the card itself
/// gives each file room to breathe.
struct LibraryEntryCard: View {
  var entry: LibraryEntry
  var folderName: String?
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: entry.icon, size: 20)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: 38, height: 38)
        .background(MemoraPalette.selection,
                    in: RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous))
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(entry.title)
          .font(.title3.weight(.semibold))
          .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
          .fixedSize(horizontal: false, vertical: true)
        Text(metadata)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        if entry.needsAttention, case .meeting(let meeting) = entry {
          MeetingStatusLabel(status: meeting.status)
        }
        if let sharedBy {
          SharedOwnerBadge(ownerName: sharedBy)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if isSelecting {
        Image(icon: isSelected ? .checkmarkCircleFill : .circle, size: 20)
          .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(MemoraPalette.textSecondary))
          .padding(.top, MemoraSpacing.xxs)
          .accessibilityHidden(true)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .strokeBorder(MemoraPalette.border, lineWidth: 1)
    }
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "開きます")
  }

  /// Meeting time, length and folder. The summary stays in the document.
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
    if let folderName, !folderName.isEmpty {
      parts.append(folderName)
    }
    return parts.joined(separator: " · ")
  }
}
