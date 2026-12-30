import PhotosUI
import SwiftUI
import UIKit

/// A recording opened from the journal's day page. It shows the short story,
/// the tasks that belong to the recording, its photos and one way into the
/// full minutes. Taking it off the journal never deletes the record.
struct JournalItemSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var item: JournalTimelineItem
  var onOpenRecord: (UUID) -> Void = { _ in }

  @State private var photoItem: PhotosPickerItem?
  @State private var isPhotoLoading = false
  @State private var editingPhoto: PhotoEditRequest?

  private var meeting: Meeting? {
    switch item {
    case .record(let meeting):
      return meeting
    case .calendarEvent(let event):
      return event.meetingID.flatMap { model.meeting(id: $0) }
    case .entry(let entry):
      return entry.meetingID.flatMap { model.meeting(id: $0) }
    default:
      return nil
    }
  }

  private var linkedEvent: JournalCalendarEvent? {
    if case .calendarEvent(let event) = item { return event }
    return nil
  }

  private var linkedEntry: LifeLogEntry? {
    if case .entry(let entry) = item { return entry }
    return nil
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        header
        if let meeting {
          let tasks = tasks(for: meeting)
          if !tasks.isEmpty {
            taskCard(tasks)
          }
          photoRow(meeting)
          actions(meeting)
        }
      }
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.page)
    }
    .background(MemoraPalette.background)
    .memoraSheet(MemoraSheetConfiguration(
      detents: typeSize.isAccessibilitySize ? [.large] : [.fraction(0.76), .large]
    ))
    .loadsSelectedPhoto($photoItem, isLoading: $isPhotoLoading) { data in
      editingPhoto = PhotoEditRequest(data: data)
    }
    .sheet(item: $editingPhoto) { request in
      PhotoEditorView(source: request.data) { edited in
        guard let meeting,
              let original = ImageDownscale.jpeg(edited, maxSide: 1024, quality: 0.85) else { return }
        model.addMeetingPhoto(meeting.id, data: original)
      }
    }
  }

  private var titleText: String {
    meeting?.displayTitle ?? linkedEntry?.title ?? linkedEvent?.title ?? "記録"
  }

  private var startDate: Date {
    linkedEvent?.start ?? linkedEntry?.occurredAt ?? meeting?.createdAt ?? .now
  }

  private var endDate: Date {
    if let linkedEvent { return linkedEvent.end }
    if let meeting, meeting.duration > 0 {
      return startDate.addingTimeInterval(meeting.duration)
    }
    return startDate
  }

  private var headerMeta: String {
    let start = JournalDayLinePlan.clock(startDate)
    let timeText: String
    if endDate > startDate {
      timeText = "\(start)〜\(JournalDayLinePlan.clock(endDate))"
    } else {
      timeText = start
    }
    let location = linkedEvent?.location ?? linkedEntry?.locationName
    if let location, !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return "\(timeText) · \(location)"
    }
    return timeText
  }

  private var summaryText: String {
    let meetingSource: String
    if let meeting {
      if !meeting.shortSummaryPreview.isEmpty {
        meetingSource = meeting.shortSummaryPreview
      } else if !meeting.summaryPreview.isEmpty {
        meetingSource = meeting.summaryPreview
      } else if !meeting.keyPoints.isEmpty {
        meetingSource = meeting.keyPoints.joined(separator: "。")
      } else {
        meetingSource = meeting.notes
      }
    } else {
      meetingSource = linkedEntry?.summary ?? ""
    }
    return JournalRecapWriter.excerpt(meetingSource, limit: 170)
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(headerMeta)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          Text(titleText)
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        }
        Spacer(minLength: 0)
        if let face = JournalDigest.faces(for: [item], model: model, limit: 1).first {
          PersonAvatar(name: face.name, size: 48, photoData: face.photoData)
        }
      }
      let summary = summaryText
      if !summary.isEmpty {
        Text(summary)
          .font(MemoraTypography.readingBody)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineSpacing(MemoraTypography.readingLineSpacing)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, MemoraSpacing.md)
      }
    }
  }

  private func tasks(for meeting: Meeting) -> [MemoraTask] {
    model.tasks
      .filter { $0.meetingID == meeting.id }
      .sorted { lhs, rhs in
        if lhs.isCompleted != rhs.isCompleted { return lhs.isCompleted && !rhs.isCompleted }
        let left = lhs.dueDate ?? .distantFuture
        let right = rhs.dueDate ?? .distantFuture
        if left != right { return left < right }
        return lhs.id.uuidString < rhs.id.uuidString
      }
      .prefix(4)
      .map { $0 }
  }

  private func taskCard(_ tasks: [MemoraTask]) -> some View {
    VStack(spacing: 0) {
      ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
        if index > 0 {
          MemoraRowDivider(leadingInset: MemoraSpacing.touchTarget + MemoraSpacing.sm,
                           trailingInset: MemoraSpacing.lg)
            .padding(.leading, MemoraSpacing.md)
        }
        taskRow(task)
      }
    }
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func taskRow(_ task: MemoraTask) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.sm) {
      Button {
        withAnimation(reduceMotion ? nil : .snappy) {
          model.toggleTask(task.id)
        }
        let updated = model.tasks.first { $0.id == task.id }
        InteractionFeedback.shared.send(updated?.isCompleted == !task.isCompleted ? .selection : .error)
      } label: {
        MemoraCheckCircle(isOn: task.isCompleted, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(task.title)を\(task.isCompleted ? "未完了に戻す" : "完了にする")")
      .accessibilityValue(task.isCompleted ? "完了" : "未完了")

      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(task.title)
          .font(MemoraTypography.body)
          .memoraStruck(task.isCompleted)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        if !task.isCompleted, let due = dueText(task) {
          Text(due)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.top, MemoraSpacing.xs)
      .padding(.trailing, MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, MemoraSpacing.xs)
    .padding(.leading, MemoraSpacing.xs)
  }

  private func dueText(_ task: MemoraTask) -> String? {
    if let due = task.dueDate {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "ja_JP")
      formatter.dateFormat = "M/d(E)"
      return "\(formatter.string(from: due)) まで"
    }
    if let phrase = task.dueDatePhrase?.trimmingCharacters(in: .whitespacesAndNewlines), !phrase.isEmpty {
      return phrase
    }
    return nil
  }

  private func photoRow(_ meeting: Meeting) -> some View {
    let photos = meeting.photoFileNames ?? []
    return HStack(alignment: .top, spacing: MemoraSpacing.sm + MemoraSpacing.xxs) {
      JournalPhotoFan(names: photos) {
        InteractionFeedback.shared.send(.tap)
        openRecord(meeting)
      }
      Button {
        InteractionFeedback.shared.send(.tap)
        openRecord(meeting)
      } label: {
        MemoraDrawnTemplateThumb(choice: nil, width: 44)
          .frame(width: 84, height: 84)
          .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("議事録を開く")

      PhotosPicker(selection: $photoItem, matching: .images) {
        Image(icon: .photoBadgePlus, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 84, height: 84)
          .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("写真を追加")
      .disabled(isPhotoLoading)
    }
  }

  @ViewBuilder
  private func photoTile(name: String?) -> some View {
    if let name {
      Button {
        InteractionFeedback.shared.send(.tap)
        if let meeting { openRecord(meeting) }
      } label: {
        JournalItemPhoto(name: name)
          .frame(width: 84, height: 84)
          .clipShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityLabel("写真を開く")
    } else {
      Image(icon: .photo, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 84, height: 84)
        .background(MemoraPalette.selection, in: RoundedRectangle(cornerRadius: JournalRadius.tile, style: .continuous))
        .accessibilityHidden(true)
    }
  }

  private func actions(_ meeting: Meeting) -> some View {
    VStack(spacing: MemoraSpacing.sm) {
      Button {
        InteractionFeedback.shared.send(.tap)
        openRecord(meeting)
      } label: {
        Text("議事録を開く")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .frame(maxWidth: .infinity)
      .accessibilityHint("この記録の議事録と文字起こしを開きます")

      Button("ジャーナルから外す") {
        InteractionFeedback.shared.send(.tap)
        let identifiers = hideIdentifiers
        for identifier in identifiers {
          JournalPreferences.hide(identifier)
        }
        model.scheduleUndo(UndoAction(
          message: "ジャーナルから外しました。元の記録は残っています。",
          undo: {
            for identifier in identifiers {
              JournalPreferences.unhide(identifier)
            }
            return true
          },
          finalize: {}
        ))
        dismiss()
      }
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .buttonStyle(.plain)
      .accessibilityHint("表示だけを外します。元の記録は消えません。")
    }
    .padding(.top, MemoraSpacing.section)
  }

  /// A recording tied to a calendar event is hidden by both its row and the
  /// recording id, so turning the calendar off cannot bring it back.
  private var hideIdentifiers: [String] {
    var identifiers = [item.id]
    switch item {
    case .calendarEvent(let event):
      if let meetingID = event.meetingID {
        identifiers.append("record-\(meetingID.uuidString)")
      }
    case .entry(let entry):
      if let meetingID = entry.meetingID {
        identifiers.append("record-\(meetingID.uuidString)")
      }
    default:
      break
    }
    return Array(Set(identifiers)).sorted()
  }

  private func openRecord(_ meeting: Meeting) {
    dismiss()
    onOpenRecord(meeting.id)
  }
}

private struct JournalItemPhoto: View {
  var name: String
  @State private var image: UIImage?

  var body: some View {
    Group {
      if let image {
        Image(uiImage: image)
          .resizable()
          .scaledToFill()
      } else {
        Image(icon: .photo, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MemoraPalette.selection)
    .task(id: name) {
      image = await MediaImageCache.image(named: name, maxPixelSize: 360)
    }
  }
}
