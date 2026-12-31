import PhotosUI
import SwiftUI
import UIKit

struct MeetingDetailView: View {
  @Environment(MemoraModel.self) var model
  @Environment(\.dismiss) var dismiss
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @Environment(\.dynamicTypeSize) var typeSize
  var meetingID: UUID
  @State var detailTab: RootTab?
  @State var screenID = UUID()
  /// When set, the transcript opens and plays from here — used when an AI answer's
  /// source line is tapped.
  var initialPlaybackStart: TimeInterval?
  /// True when this detail is opened inside a sheet (from an AI answer), where
  /// the root transport is hidden behind it. The bar is then shown at this
  /// screen's own bottom, where nothing else floats.
  var showsLocalPlaybackBar = false
  /// True when wrapped as a sheet root with its own close control.
  var isSheetRoot = false
  /// Set when this page is pushed inside a sheet, such as search results.
  /// Another page opens in the app's own stack, so the sheet closes first.
  var leaveSheet: (() -> Void)?
  @State var selectedSection = MeetingDetailSection.summary
  @State var isCoverVisible = true
  @State var coverHeight: CGFloat = 0
  @State var isTopStripEmpty = false
  @State var isRenaming = false
  @State var isAddingTask = false
  @State var isEditingHighlights = false
  @State var isReviewingExtraction = false
  @State var isDeleting = false
  @State var isRemovingAudio = false
  @State var isSummaryGenerationPresented = false
  @State var isSummaryHistoryPresented = false
  @State var isPrivacyPresented = false
  @State var isAddingPeople = false
  @State var isChoosingSpace = false
  @State var isNamingVoices = false
  @State var sharePayload: SharePayload?
  @State var sharedPDFURL: URL?
  @State var shareTarget: Meeting?

  struct SharePayload: Identifiable {
    let id = UUID()
    var items: [Any]
  }
  @State var statusAlert: StatusAlert?
  @State var player = AudioPlayerService()
  /// The line the initial time points at, highlighted even without audio.
  @State var focusedSegmentID: UUID?
  @State var followUps: [TaskFollowUp] = []
  /// Set while the transcript is being searched.
  @State var transcriptSearch: TranscriptSearch?
  /// Set when this sheet-opened detail has begun playing, so its local bar stays.
  @State var localPlaybackStarted = false
  /// The initial time is applied once; a later `onAppear` must not seek again.
  @State var didApplyInitialPlayback = false
  @State var pendingScrollSegmentID: UUID?

  @State var isSavingToNotion = false
  @State var pdfExport = DocumentPDFExportSession()
  @Environment(\.openURL) var openURL

  /// Held here so the saved underline plays once for a just-recorded meeting.
  @State var justSavedMeetingID: UUID?
  @State var savedLineTask: Task<Void, Never>?
  /// Briefly shown after a working record becomes ready while on screen.
  @State var showsFinishedFlash = false
  @State var finishFlashTask: Task<Void, Never>?
  /// The person chose to read what is already there instead of waiting.
  @State var readsWhileWorking = false

  struct StatusAlert: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    /// Where the message can be checked, such as a Notion page that was written.
    var linkURL: URL?
  }

  func playbackAndShareActions(_ meeting: Meeting) -> some ToolbarContent {
    MeetingDetailToolbarActions(
      hasAudio: meeting.hasPlaybackAudio,
      isPlaying: player.isPlaying,
      isRecording: model.isRecording,
      play: { player.toggle() },
      share: {
        shareTarget = meeting
      }
    )
  }

  var body: some View {
    let currentMeeting = model.meeting(id: meetingID)
    let failureMessage: String? = {
      if case .failed(let message) = currentMeeting?.status { return message }
      return nil
    }()
    let showsFailure = currentMeeting.map { meeting in
      guard case .failed = meeting.status else { return false }
      return !hasReadableContent(meeting)
    } ?? false
    let reservesFooter = typeSize.isAccessibilitySize && !showsLocalPlaybackBar
    Group {
      if let meeting = currentMeeting {
        if coversWhileWorking(meeting) {
          if case .transcribing = meeting.status,
             let progress = model.transcriptionProgress[meeting.id], progress.heard > 0 {
            transcribingPage(meeting, progress: progress)
          } else {
            waitingPage(meeting)
          }
        } else if showsFailure, let failureMessage {
          failurePage(meeting, message: failureMessage)
        } else {
          detailPage(meeting, reservesFooter: reservesFooter)
        }
      } else {
        MemoraEmptyState(illustration: .gone, title: "ノートが見つかりません", message: "削除されたか、このiPhoneにありません。")
      }
    }
    .overlay(alignment: .top) {
      if showsFinishedFlash, !reduceMotion, let currentMeeting {
        SummaryReadyCurtain(tone: model.tone(for: currentMeeting))
          .id(currentMeeting.id)
      }
    }
    .memoraScreenEntrance()
    .navigationBarTitleDisplayMode(.inline)
    .navigationTitle("記録")
    .navigationBarBackButtonHidden(isSheetRoot)
    .memoraBackButton(!isSheetRoot)
    .toolbar {
      ToolbarItem(placement: .principal) {
        if isCoverVisible {
          Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityLabel(currentMeeting?.displayTitle ?? "記録")
            .accessibilityAddTraits(.isHeader)
        } else {
          Text(currentMeeting?.displayTitle ?? "記録")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
        }
      }
      if let meeting = currentMeeting {
        if isSavingToNotion {
          ToolbarItem(placement: .topBarTrailing) {
            MemoraSpinner(label: "Notionへ保存中", immediate: true)
          }
        }
        playbackAndShareActions(meeting)
        ToolbarMenuActionItem {
          overflowMenu(meeting, includesShareAndPlayback: false)
        }
      }
    }
    .sheet(isPresented: $isRenaming) {
      if let meeting = model.meeting(id: meetingID) {
        RenameMeetingSheet(meeting: meeting)
      }
    }
    .sheet(isPresented: $isSummaryGenerationPresented) {
      SummaryGenerationSheet(meetingID: meetingID)
    }
    .sheet(isPresented: $isSummaryHistoryPresented) {
      SummaryHistoryView(meetingID: meetingID)
    }
    .sheet(isPresented: $isPrivacyPresented) {
      RecordPrivacySettingsView(meetingID: meetingID)
    }
    .sheet(isPresented: $isAddingTask) { AddTaskView(meetingID: meetingID) }
    .fullScreenCover(isPresented: $isReviewingExtraction) { SummaryExtractionView(meetingID: meetingID) }
    .sheet(isPresented: $isEditingHighlights) { MeetingHighlightsEditor(meetingID: meetingID) }
    .sheet(isPresented: $isNamingVoices) { SpeakerNamingSheet(meetingID: meetingID) }
    .sheet(isPresented: $isAddingPeople) {
      AddPeopleSheet(meetingID: meetingID)
    }
    .sheet(isPresented: $isChoosingSpace) {
      FolderPickerSheet(target: .meeting(meetingID), initialMode: .move)
    }
    .sheet(item: $shareTarget) { NoteShareSheet(meeting: $0) }
    .sheet(item: $sharePayload, onDismiss: cleanUpSharedFiles) { payload in
      ActivityView(items: payload.items)
    }
    .confirmationDialog("音声を削除しますか？", isPresented: $isRemovingAudio, titleVisibility: .visible) {
      Button("音声を削除", role: .destructive) {
        model.removeMeetingAudio(meetingID)
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("文字起こし・要約・ノート・タスクは残ります。元に戻せるのは、消した直後の数秒だけです。")
    }
    .alert(item: $statusAlert) { alert in
      if let url = alert.linkURL {
        return Alert(
          title: Text(alert.title),
          message: Text(alert.message),
          primaryButton: .default(Text("開いて確認")) { openURL(url) },
          secondaryButton: .cancel(Text("OK"))
        )
      }
      return Alert(
        title: Text(alert.title),
        message: Text(alert.message),
        dismissButton: .default(Text("OK"))
      )
    }
    .onAppear {
      detailTab = model.selectedTab
      if initialPlaybackStart != nil, model.meeting(id: meetingID)?.transcript.isEmpty == false {
        readsWhileWorking = true
      }
      model.pushActiveDetail(meetingID, screen: screenID)
      if let meeting = model.meeting(id: meetingID) {
        player.load(input: meeting.audioPlaybackInput, title: meeting.displayTitle)
        if !didApplyInitialPlayback, let start = initialPlaybackStart {
          didApplyInitialPlayback = true
          focusedSegmentID = meeting.transcript.last { $0.timestamp <= start }?.id
        }
        noteIfOpenedFromSave(meeting)
      }
    }
    .onChange(of: currentMeeting?.audioPlaybackInput) { _, input in
      player.load(input: input, title: currentMeeting?.displayTitle ?? "")
    }
    .onChange(of: currentMeeting?.status) { old, new in
      guard let old, let new else { return }
      if isWorking(old), !isWorking(new) {
        readsWhileWorking = false
        if new == .ready {
          showFinishedMoment()
        } else if case .failed = new {
          player.pause()
        }
      }
    }
    .onChange(of: player.isPlaying) { _, playing in
      // The transport is handed to the floating controls once playback has
      // begun, and stays for the rest of the visit. Inside a sheet those
      // controls are hidden behind it, so the bar is drawn here instead.
      guard playing else { return }
      if showsLocalPlaybackBar {
        localPlaybackStarted = true
      } else {
        model.activePlayback = player
      }
    }
    .onChange(of: player.errorMessage, initial: true) { _, message in
      if let message { statusAlert = StatusAlert(title: "音声を再生できません", message: message) }
    }
    .onChange(of: model.isRecording) { _, recording in
      // A recording owns the audio session, so playback steps aside.
      if recording { player.pause() }
    }
    .onChange(of: model.detailPlaybackRequest) { _, request in
      guard let request, request.meetingID == meetingID,
            let meeting = model.meeting(id: meetingID) else { return }
      applyPlaybackRequest(request.time, meeting: meeting, segmentID: request.segmentID)
      model.detailPlaybackRequest = nil
    }
    .onChange(of: model.recordAIEditDestination) { _, destination in
      guard let destination, destination.id == meetingID, model.isActiveDetail(meetingID) else { return }
      selectedSection = destination.field == .summary ? .summary : .notes
      model.recordAIEditDestination = nil
    }
    .onDisappear {
      player.stop()
      savedLineTask?.cancel()
      savedLineTask = nil
      finishFlashTask?.cancel()
      finishFlashTask = nil
      if model.activePlayback === player {
        model.activePlayback = nil
      }
      model.popActiveDetail(screen: screenID)
      pdfExport.cancel()
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if let meeting = model.meeting(id: meetingID),
         showsLocalPlaybackBar, meeting.hasPlaybackAudio, localPlaybackStarted, !model.isInlineEditing {
        MeetingPlaybackBar(player: player)
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.bottom, MemoraSpacing.sm)
          .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
      }
    }
    .animation(reduceMotion ? nil : MemoraMotion.control, value: localPlaybackStarted)
    .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.12), value: currentMeeting.map { coversWhileWorking($0) })
    .memoraCoverBar(isCoverVisible ? currentMeeting.map { model.tone(for: $0) } : nil)
    .disabled(pdfExport.isRunning)
    .accessibilityHidden(pdfExport.isRunning)
    .overlay {
      if let progress = pdfExport.progress {
        ZStack {
          MemoraPalette.scrim.ignoresSafeArea().accessibilityHidden(true)
          DocumentPDFExportProgressView(progress: progress) { pdfExport.cancel() }
        }
      }
    }
  }

}