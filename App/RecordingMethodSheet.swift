import SwiftUI

/// The recording sheet for a coming event. It opens almost full height with
/// the date tile and title, where it will be filed, what the last meeting
/// left open, and one clear way to begin.
struct RecordingMethodSheet: View {
  var meeting: UpcomingMeeting
  var onChoose: (RecordingMethod, UUID?) -> Void
  /// Opens an earlier record from the brief.
  var onOpenRecord: (UUID) -> Void = { _ in }

  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var destinationFolderID: UUID?
  @State private var initializedDestination = false
  /// Resolved once, so redrawing the sheet does not query EventKit again.
  @State private var seriesID: String?

  var body: some View {
    // What earlier meetings of this series left open, gathered once.
    let brief = model.meetingBrief(for: meeting, folderID: destinationFolderID,
                                    seriesID: seriesID)

    NavigationStack {
      VStack(spacing: 0) {
        ScrollView {
          VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
            header
              .padding(.horizontal, MemoraSpacing.xs)
              .memoraEnter()

            destinationRow
              .memoraEnter()

            if methods.count > 1 {
              VStack(spacing: MemoraSpacing.md) {
                ForEach(methods) { method in
                  Button {
                    onChoose(method, destinationFolderID)
                  } label: {
                    row(for: method)
                  }
                  .buttonStyle(.plain)
                  .memoraEnter()
                }
              }
              .padding(.horizontal, MemoraSpacing.xs)
            }

            if let brief {
              MeetingBriefSection(brief: brief, onOpenRecord: onOpenRecord)
                .padding(.horizontal, MemoraSpacing.xs)
                .memoraEnter()
            }
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.top, MemoraSpacing.xs)
          .padding(.bottom, MemoraSpacing.xl)
        }
        .background(MemoraPalette.background)

        if let singleMethod = methods.first, methods.count == 1 {
          Button {
            onChoose(singleMethod, destinationFolderID)
          } label: {
            Text("録音する")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.rowMinHeight))
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.bottom, MemoraSpacing.xl)
          .padding(.top, MemoraSpacing.sm)
          .memoraEnter()
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle("")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .memoraScreenEntrance()
    .task {
      if seriesID == nil {
        seriesID = CalendarService.series(forEventID: meeting.id)?.externalIdentifier
      }
      guard !initializedDestination else { return }
      destinationFolderID = model.autoFilingFolder(forEventID: meeting.id)
      initializedDestination = true
    }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      CalendarDateTile(date: meeting.start)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(meeting.title)
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
          .memoraTitleReveal()
        Text(UpcomingMeetingFormat.dateAndTime(meeting))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
  }

  /// Where this recording will be filed, before it starts. Choosing another
  /// folder here is more specific than the saved series rule, so it is kept for
  /// this recording.
  private var destinationRow: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.sm))
      : AnyLayout(HStackLayout(spacing: MemoraSpacing.md))
    return layout {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: .folder, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        Text("保存先")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        if !typeSize.isAccessibilitySize { Spacer(minLength: MemoraSpacing.sm) }
        Text(destinationName)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
          .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
          .fixedSize(horizontal: false, vertical: true)
      }
      Menu {
        Button("未分類") { destinationFolderID = nil }
        ForEach(flattenedFolders, id: \.id) { folder in
          Button(folderIndentedName(folder)) { destinationFolderID = folder.id }
        }
      } label: {
        Text("変更")
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("保存先フォルダを変更")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.xs)
    .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var destinationName: String {
    guard let destinationFolderID, let folder = model.space(id: destinationFolderID) else {
      return "未分類"
    }
    return folder.name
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

      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(method.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(method.detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }

      Spacer(minLength: MemoraSpacing.sm)

      MemoraDisclosureArrow()
    }
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
    .contentShape(Rectangle())
  }
}
