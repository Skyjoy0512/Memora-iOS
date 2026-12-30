import SwiftUI

/// A file in the Library, a folder or Home. It is a flat row, not a box: the
/// title carries the hierarchy, and the canvas is the only background.
struct LibraryFileRow: View {
  var entry: LibraryEntry
  var folderName: String?
  /// The colour before the folder name. Sand when the record has no folder.
  var folderTone: MemoraTone = .suna
  var isSelecting = false
  var isSelected = false
  var sharedBy: String?
  var onSelect: (() -> Void)? = nil

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @ViewBuilder var body: some View {
    if case .meeting(let meeting) = entry {
      NoteListRow(
        meeting: meeting,
        folderName: folderName,
        folderTone: folderTone,
        isSelecting: isSelecting,
        isSelected: isSelected,
        sharedBy: sharedBy,
        onSelect: onSelect
      )
    } else {
      nonMeetingRow
    }
  }

  private var nonMeetingRow: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Group {
        if case .source(let source) = entry {
          ProjectSourceThumbnail(source: source, size: MemoraFileTile.rowSize)
        } else if case .document(let document) = entry {
          MemoraFileTile(kind: document.fileKind, icon: entry.icon)
        } else {
          MemoraFileTile(icon: entry.icon)
        }
      }
      .padding(.top, MemoraSpacing.xxs)
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(entry.title)
          .font(MemoraTypography.rowTitle)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
          .fixedSize(horizontal: false, vertical: true)
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
          Text(metadata)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
          if let folderName, !folderName.isEmpty {
            Text("·")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
            MemoraFolderLabel(name: folderName, tone: folderTone)
          }
        }
        if let sharedBy {
          SharedOwnerBadge(ownerName: sharedBy)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      if isSelecting {
        Image(icon: isSelected ? .checkmarkCircleFill : .circle,
              size: MemoraIconMetrics.glyph)
          .foregroundStyle(isSelected ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
          .scaleEffect(isSelected ? 1.08 : 1)
          .transition(.scale(scale: 0.45).combined(with: .opacity))
          .padding(.top, MemoraSpacing.xs)
          .accessibilityHidden(true)
      }
    }
    .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 200, damping: 19), value: isSelecting)
    .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 200, damping: 19), value: isSelected)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "開きます")
  }

  /// Meeting time, length and folder. The summary stays in the document.
  private var metadata: String {
    var parts: [String] = []
    let calendar = Calendar.current
    switch entry {
    case .meeting(let meeting):
      parts.append("\(relativeDay(meeting.createdAt)) \(MemoraFormat.meetingTime(meeting.createdAt))")
      if meeting.duration > 0 { parts.append(MemoraFormat.durationLabel(meeting.duration)) }
    case .source(let source):
      parts.append(source.kindLabel)
      parts.append(relativeDay(source.createdAt))
    case .document(let document):
      if document.kind == .slides {
        parts.append("スライド \(document.slides.count)枚")
        parts.append(relativeDay(document.updatedAt))
      } else {
        parts.append("文書")
        if calendar.isDateInToday(document.updatedAt) {
          parts.append("今日 \(MemoraFormat.meetingTime(document.updatedAt))")
        } else {
          parts.append(relativeDay(document.updatedAt))
        }
      }
    }
    return parts.joined(separator: " · ")
  }

  private func relativeDay(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "今日" }
    if calendar.isDateInYesterday(date) { return "昨日" }
    return Self.listDayFormatter.string(from: date)
  }

  private static let listDayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d"
    return formatter
  }()
}
