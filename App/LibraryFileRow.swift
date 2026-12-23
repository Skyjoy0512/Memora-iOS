import SwiftUI

/// A file in the Library, a folder or Home. It is a flat row, not a box: the
/// title carries the hierarchy, and the canvas is the only background.
struct LibraryFileRow: View {
  var entry: LibraryEntry
  var folderName: String?
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Group {
        if case .source(let source) = entry {
          ProjectSourceThumbnail(source: source, size: 24, iconSize: 17)
        } else {
          Image(icon: entry.icon, size: 18)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(width: 24, height: 24)
        }
      }
      .padding(.top, 3)
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 5) {
        Text(entry.title)
          .font(.headline)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
          .fixedSize(horizontal: false, vertical: true)
        Text(metadata)
          .font(MemoraTypography.metadata)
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
          .padding(.top, 4)
          .accessibilityHidden(true)
      } else {
        Image(icon: .chevronRight, size: 11)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.top, 5)
          .accessibilityHidden(true)
      }
    }
    .padding(.vertical, MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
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
