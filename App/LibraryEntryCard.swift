import SwiftUI

/// A file in the Library, a folder or Home. It reads as one sheet of paper:
/// a quiet type mark, a large title, and the facts that identify the record.
struct LibraryEntryCard: View {
  var entry: LibraryEntry
  var folderName: String?
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: entry.icon, size: 20)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: 24, height: 24)
        .padding(.top, 3)
        .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: 6) {
        Text(entry.title)
          .font(.system(.title3, design: .default).weight(.semibold))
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
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .strokeBorder(MemoraPalette.border.opacity(colorScheme == .dark ? 0.8 : 0.5),
                      lineWidth: 0.5)
    }
    .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.035),
            radius: 8, y: 3)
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
