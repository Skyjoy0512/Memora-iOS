import SwiftUI

/// The half-height sheet that asks how to record a coming event. An event with
/// a meeting link offers the web recording first.
struct RecordingMethodSheet: View {
  var meeting: UpcomingMeeting
  var onChoose: (RecordingMethod, UUID?) -> Void
  /// Opens an earlier record from the brief.
  var onOpenRecord: (UUID) -> Void = { _ in }

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var destinationFolderID: UUID?
  @State private var initializedDestination = false
  /// Resolved once, so redrawing the sheet does not query EventKit again.
  @State private var seriesID: String?

  var body: some View {
    // What earlier meetings of this series left open, gathered once.
    let brief = model.meetingBrief(for: meeting, folderID: destinationFolderID,
                                    seriesID: seriesID)

    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          VStack(alignment: .leading, spacing: 4) {
            Text("\(UpcomingMeetingFormat.day(meeting.start)) \(UpcomingMeetingFormat.timeRange(meeting))")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(meeting.calendarColor ?? .accentColor)
            Text(meeting.title)
              .font(MemoraTypography.editorialTitle.bold())
              .lineLimit(2)
          }

          destinationRow

          VStack(spacing: MemoraSpacing.md) {
            ForEach(methods) { method in
              Button {
                onChoose(method, destinationFolderID)
              } label: {
                row(for: method)
              }
              .buttonStyle(.plain)
            }
          }

          if let brief {
            MeetingBriefSection(brief: brief, onOpenRecord: onOpenRecord)
              .padding(.top, MemoraSpacing.sm)
          }
        }
        .padding(.horizontal, MemoraSpacing.xl)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.xl)
      }
      .background(MemoraPalette.background)
      .navigationTitle("録音方法")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    // With a brief to read, the sheet can be pulled up to full height.
    .presentationDetents(brief == nil ? [.medium, .large] : [.medium, .large])
    .presentationDragIndicator(.visible)
    .task {
      if seriesID == nil {
        seriesID = CalendarService.series(forEventID: meeting.id)?.externalIdentifier
      }
      guard !initializedDestination else { return }
      destinationFolderID = model.autoFilingFolder(forEventID: meeting.id)
      initializedDestination = true
    }
  }

  /// Where this recording will be filed, before it starts. Choosing another
  /// folder here is more specific than the saved series rule, so it is kept for
  /// this recording.
  private var destinationRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .folder)
        .frame(width: 24)
        .foregroundStyle(MemoraPalette.textSecondary)
      VStack(alignment: .leading, spacing: 2) {
        Text("保存先").font(.body.weight(.semibold))
        Text(destinationName)
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 8)
      Menu {
        Button("未分類") { destinationFolderID = nil }
        ForEach(flattenedFolders, id: \.id) { folder in
          Button(folderIndentedName(folder)) { destinationFolderID = folder.id }
        }
      } label: {
        Text("変更")
          .font(MemoraTypography.secondary.weight(.medium))
          .frame(minWidth: 44, minHeight: 44)
      }
      .tint(MemoraPalette.textPrimary)
      .accessibilityLabel("保存先フォルダを変更")
    }
    .padding(.vertical, MemoraSpacing.sm)
  }

  private var destinationName: String {
    guard let destinationFolderID, let folder = model.space(id: destinationFolderID) else {
      return "未分類"
    }
    return model.folderLocationName(folder.id)
  }

  private var flattenedFolders: [MemoraSpace] {
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for folder in model.childFolders(of: parent) {
        result.append(folder)
        appendChildren(of: folder.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private func folderIndentedName(_ folder: MemoraSpace) -> String {
    String(repeating: "　", count: max(0, model.folderDepth(folder.id) - 1)) + folder.name
  }

  private var methods: [RecordingMethod] {
    guard FeatureFlags.isOnlineMeetingCaptureEnabled else { return [.inPerson] }
    return meeting.isOnline ? [.online, .inPerson] : [.inPerson, .online]
  }

  private func row(for method: RecordingMethod) -> some View {
    HStack(spacing: MemoraSpacing.lg) {
      MemoraInterfaceIcon(icon: method.icon)

      VStack(alignment: .leading, spacing: 2) {
        Text(method.title)
          .font(.body.weight(.semibold))
          .foregroundStyle(.primary)
        Text(method.detail)
          .font(.footnote)
          .foregroundStyle(.secondary)
      }

      Spacer(minLength: 8)

      Image(icon: .chevronRight, size: 13)
        .foregroundStyle(.tertiary)
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    .contentShape(Rectangle())
  }
}
