import PhotosUI
import SwiftUI
import UIKit

struct MeetingDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  @State private var detailTab: RootTab?
  @State private var screenID = UUID()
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
  @State private var selectedSection = MeetingDetailSection.summary
  @State private var isCoverVisible = true
  @State private var coverHeight: CGFloat = 0
  @State private var isTopStripEmpty = false
  @State private var isRenaming = false
  @State private var isAddingTask = false
  @State private var isEditingHighlights = false
  @State private var isReviewingExtraction = false
  @State private var isDeleting = false
  @State private var isRemovingAudio = false
  @State private var isSummaryGenerationPresented = false
  @State private var isSummaryHistoryPresented = false
  @State private var isPrivacyPresented = false
  @State private var isAddingPeople = false
  @State private var isChoosingSpace = false
  @State private var isNamingVoices = false
  @State private var sharePayload: SharePayload?
  @State private var sharedPDFURL: URL?
  @State private var shareTarget: Meeting?

  private struct SharePayload: Identifiable {
    let id = UUID()
    var items: [Any]
  }
  @State private var statusAlert: StatusAlert?
  @State private var player = AudioPlayerService()
  /// The line the initial time points at, highlighted even without audio.
  @State private var focusedSegmentID: UUID?
  @State private var followUps: [TaskFollowUp] = []
  /// Set while the transcript is being searched.
  @State private var transcriptSearch: TranscriptSearch?
  /// Set when this sheet-opened detail has begun playing, so its local bar stays.
  @State private var localPlaybackStarted = false
  /// The initial time is applied once; a later `onAppear` must not seek again.
  @State private var didApplyInitialPlayback = false
  @State private var pendingScrollSegmentID: UUID?

  @State private var isSavingToNotion = false
  @State private var pdfExport = DocumentPDFExportSession()
  @Environment(\.openURL) private var openURL

  /// Held here so the saved underline plays once for a just-recorded meeting.
  @State private var justSavedMeetingID: UUID?
  @State private var savedLineTask: Task<Void, Never>?
  /// Briefly shown after a working record becomes ready while on screen.
  @State private var showsFinishedFlash = false
  @State private var finishFlashTask: Task<Void, Never>?
  /// The person chose to read what is already there instead of waiting.
  @State private var readsWhileWorking = false

  private struct StatusAlert: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    /// Where the message can be checked, such as a Notion page that was written.
    var linkURL: URL?
  }

  private func playbackAndShareActions(_ meeting: Meeting) -> some ToolbarContent {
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

  // MARK: - Waiting and failure

  private func isWorking(_ status: MeetingStatus) -> Bool {
    switch status {
    case .importing, .transcribing, .organizing: true
    default: false
    }
  }

  /// Anything the person can already read or listen back to by place. A failed
  /// step never hides it.
  private func hasReadableContent(_ meeting: Meeting) -> Bool {
    !meeting.transcript.isEmpty
      || !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || meeting.photoFileNames?.isEmpty == false
      || !meeting.recordingMarkers.isEmpty
  }

  /// The tall cover is for a record whose first summary is still to come.
  /// Making a summary again keeps the current one on the screen.
  private func coversWhileWorking(_ meeting: Meeting) -> Bool {
    isWorking(meeting.status) && !readsWhileWorking
      && meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// While the record is being made, or when it failed, its cover grows over the
  /// whole page. It folds back to the ordinary height when the text is ready.
  private func coverPage<Content: View>(_ meeting: Meeting, fill: Double? = nil,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
    let tone = model.tone(for: meeting)
    return GeometryReader { geometry in
      ScrollView {
        content()
          .padding(.horizontal, MemoraSpacing.xxl)
          .padding(.bottom, MemoraSpacing.section)
          .frame(maxWidth: .infinity,
                 minHeight: max(0, geometry.size.height - model.bottomContentClearance),
                 alignment: .topLeading)
          .onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
          } action: { _, visible in
            if isCoverVisible != visible { isCoverVisible = visible }
          }
          .background {
            if let fill {
              MemoraWaitingCoverFill(tone: tone, progress: fill)
                .ignoresSafeArea(edges: .top)
            }
          }
          .memoraCover(tone)
          .padding(.bottom, model.bottomContentClearance)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
    .background(MemoraPalette.background)
  }

  private func waitingFill(_ meeting: Meeting) -> Double? {
    if case .importing(let progress) = meeting.status { return progress }
    return nil
  }

  private func waitingPage(_ meeting: Meeting) -> some View {
    coverPage(meeting, fill: waitingFill(meeting)) {
      VStack(alignment: .leading, spacing: 0) {
        waitingHeader(meeting)
        Spacer(minLength: MemoraSpacing.xxl)
        waitingBody(meeting)
        if hasReadableContent(meeting) {
          Button(meeting.transcript.isEmpty ? "ノートを見る" : "文字起こしを読む") {
            selectedSection = meeting.transcript.isEmpty ? .notes : .transcript
            readsWhileWorking = true
          }
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
          .padding(.top, MemoraSpacing.xl)
          .accessibilityIdentifier("record.readWhileWorking")
        }
      }
    }
  }

  /// Once the first part is written down, the cover makes room for it.
  private func transcribingPage(_ meeting: Meeting, progress: TranscriptionProgress) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          waitingHeader(meeting)
          TranscriptionProgressBar(progress: progress)
        }
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: Bool.self) { proxy in
          proxy.frame(in: .global).maxY > WindowSafeArea.insets.top + 44
        } action: { _, visible in
          if isCoverVisible != visible { isCoverVisible = visible }
        }
        .memoraCover(model.tone(for: meeting))
        TranscriptionProgressLines(progress: progress)
          .padding(.horizontal, MemoraSpacing.screen)
      }
      .padding(.bottom, model.bottomContentClearance)
    }
    .background(MemoraPalette.background)
  }

  private func waitingHeader(_ meeting: Meeting) -> some View {
    let folder = meeting.spaceID.flatMap { model.space(id: $0)?.name }
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(meeting.displayTitle)
        .memoraCalmTitle(34)
        .memoraTitleReveal()
        .memoraSavedLine(justSavedMeetingID == meeting.id) {
          if justSavedMeetingID == meeting.id { justSavedMeetingID = nil }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
      Text([MinutesDateFormat.relativeOrShortDateTime(meeting.createdAt), durationText(meeting), folder]
        .compactMap { $0 }.joined(separator: " · "))
        .font(MemoraTypography.secondary)
        .foregroundStyle(.memoraQuiet)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.top, MemoraSpacing.xs)
  }

  @ViewBuilder
  private func waitingBody(_ meeting: Meeting) -> some View {
    if case .importing(let progress) = meeting.status {
      VStack(spacing: MemoraSpacing.xxl) {
        MemoraPlaneProgress(value: progress)
          .frame(maxWidth: 320)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("音声を取り込んでいます")
            .memoraCalmTitle(28)
          Text("ほかの画面を見ていても続きます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ai.waitingStatus")
        .task(id: "import") { AccessibilityNotification.Announcement("音声を取り込んでいます").post() }
      }
      .frame(maxWidth: .infinity)
    } else if let preview = model.liveSummaryPreviews[meeting.id], !preview.isEmpty,
              waitsForSummary(meeting.status) {
      SummaryStreamingView(text: preview)
    } else {
      RecordProcessingStateView(
        title: waitingLabel(meeting.status),
        message: "ほかの画面を見ていても続きます",
        actionTitle: "ホームに戻る",
        action: { returnHome() },
        drawing: waitingDrawing(meeting.status)
      )
    }
  }

  private func waitingLabel(_ status: MeetingStatus) -> String {
    switch status {
    case .transcribing: "文字起こし中"
    case .organizing: "要約中"
    case .importing: "取り込み中"
    default: "準備しています"
    }
  }

  private func waitingDrawing(_ status: MeetingStatus) -> MemoraFramePlayer.Drawing {
    if case .organizing = status { return .summarizing }
    return .transcribing
  }

  private func waitsForSummary(_ status: MeetingStatus) -> Bool {
    if case .organizing = status { return true }
    return false
  }

  private func failurePage(_ meeting: Meeting, message: String) -> some View {
    coverPage(meeting) {
      VStack(alignment: .leading, spacing: 0) {
        waitingHeader(meeting)
        Spacer(minLength: MemoraSpacing.xxl)
        FailureOverview(message: message, retry: {
          retryFailedStep(meeting)
        }, showsSummaryDiagnostics: !meeting.transcript.isEmpty,
           showsRecordingRemains: meeting.hasAudioFiles || meeting.hasPlaybackAudio,
           hasAudio: meeting.hasPlaybackAudio, isPlaying: player.isPlaying,
           onPlayAudio: meeting.hasPlaybackAudio ? { player.toggle() } : nil)
      }
    }
  }

  private func returnHome() {
    let origin = detailTab ?? model.selectedTab
    switch origin {
    case .home: model.homePath = []
    case .library: model.libraryPath = []
    case .journal: model.journalPath = []
    case .askAI: model.libraryPath = []
    }
    model.selectedTab = .home
  }

  private func noteIfOpenedFromSave(_ meeting: Meeting) {
    guard justSavedMeetingID == nil, initialPlaybackStart == nil,
          meeting.recordingAudioManifest != nil,
          Date().timeIntervalSince(meeting.createdAt.addingTimeInterval(meeting.duration)) < 15 else { return }
    justSavedMeetingID = meeting.id
    savedLineTask?.cancel()
    savedLineTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(3))
      guard !Task.isCancelled, justSavedMeetingID == meeting.id else { return }
      justSavedMeetingID = nil
    }
  }

  private func showFinishedMoment() {
    InteractionFeedback.shared.send(.success)
    showsFinishedFlash = true
    finishFlashTask?.cancel()
    finishFlashTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(1_400))
      guard !Task.isCancelled else { return }
      showsFinishedFlash = false
    }
  }

  // MARK: - Toolbar

  @ViewBuilder
  private func overflowMenu(_ meeting: Meeting, includesShareAndPlayback: Bool) -> some View {
    Menu {
      if meeting.hasPlaybackAudio {
        Button(player.isPlaying ? "一時停止" : "再生", icon: player.isPlaying ? .pauseFill : .playFill) {
          player.toggle()
        }
        .disabled(model.isRecording)
      }
      if includesShareAndPlayback {
        Button("共有", icon: .squareAndArrowUp) {
          shareTarget = meeting
        }
      }
      if let field = aiEditField(meeting) {
        Button("AIに編集を指示", icon: .pencil) {
          model.recordAIEditRequest = RecordAIEdit.Destination(id: meeting.id, field: field)
        }
        .accessibilityIdentifier("record.aiEdit.open")
        .accessibilityHint("選んだ欄の文章をAIに書き直させます")
      }
      if !meeting.transcript.isEmpty {
        Button("文字起こしの中をさがす", icon: .magnifyingglass) {
          selectedSection = .transcript
          transcriptSearch = TranscriptSearch()
        }
        .accessibilityIdentifier("transcript.search.open")
      }
      Button("プライバシーと外部送信", icon: .lockShield) { isPrivacyPresented = true }
      Button("チームで共有", icon: .personBadgePlus) {
        Task { await model.shareMeetingWithTeam(meeting.id) }
      }
      Button("全文をPDFにする", icon: .docRichtext) {
        sharePDF(meeting)
      }
      Button("リンクをコピー", icon: .link) {
        copyLink(meeting)
      }
      Button(isSavingToNotion ? "Notionへ保存中…" : "Notionへ保存", icon: .arrowUpDoc) {
        saveToNotion(meeting)
      }
      .disabled(!NotionService.isConfigured || isSavingToNotion)
      Button(meeting.summary.isEmpty ? "要約する" : "要約し直す", icon: .docText) {
        isSummaryGenerationPresented = true
      }
      .disabled(meeting.transcript.isEmpty)
      .accessibilityIdentifier("meeting.summary.regenerate")
      if !meeting.summaryVersions.isEmpty {
        Button("要約の履歴", icon: .clockArrowCirclepath) {
          isSummaryHistoryPresented = true
        }
      }
      Button("要約をコピー", icon: .docOnDoc) {
        // The lists stand beside the text on the screen, so a copy takes both.
        UIPasteboard.general.string = MeetingShareText.make(meeting: meeting, in: model)
      }
        .disabled(meeting.summary.isEmpty)
      Button("抽出情報を確認", icon: .listBulletRectangle) { isReviewingExtraction = true }
        .accessibilityIdentifier("meeting.summary.extraction")
      Button("タスクを追加", icon: .textBadgePlus) { isAddingTask = true }
      Button("要点・決定事項を編集", icon: .pencil) { isEditingHighlights = true }
      Button("参加者を編集", icon: .personBadgePlus) { isAddingPeople = true }
      if !meeting.transcript.isEmpty, meeting.audioURL != nil {
        if SpeakerVoice.inRecord(meeting.transcript).contains(where: { $0.name == nil }) {
          Button("声に名前を付ける", icon: .personBadgePlus) { isNamingVoices = true }
        }
        Button("声ごとに分け直す", icon: .person2) {
          Task { await model.analyzeSpeakers(meeting.id) }
        }
        .disabled(model.speakerAnalysisIDs.contains(meeting.id) || model.processing.isActive(meeting.id))
      }
      if meeting.hasAudioFiles {
        Button("音声を削除（文字起こしと要約は残す）", icon: .waveformBadgeMinus) {
          isRemovingAudio = true
        }
      }
      Button("フォルダ", icon: .folder) {
        isChoosingSpace = true
      }
      Button("名前を変更", icon: .pencil) {
        isRenaming = true
      }
      Button("削除", icon: .trash, role: .destructive) {
        model.deleteMeeting(meetingID)
        dismiss()
      }
    } label: {
      ToolbarMenuGlyph("その他", icon: .ellipsis)
    }
  }

  // MARK: - Detail

  @ViewBuilder
  private func detailPage(_ meeting: Meeting, reservesFooter: Bool) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          meetingHeader(meeting)
            .id(ScrollTarget.top)

          if !meeting.recordingMarkers.isEmpty {
            RecordingMarkersView(markers: meeting.recordingMarkers,
              onSeek: !meeting.hasPlaybackAudio && meeting.transcript.isEmpty ? nil : { time in
                InteractionFeedback.shared.send(.tap)
                model.detailPlaybackRequest = DetailPlaybackRequest(meetingID: meeting.id, time: time)
              },
              onDelete: { model.removeMeetingRecordingMarker(meetingID: meeting.id, markerID: $0) })
          }

          // The section tabs belong to the record content and scroll away
          // with it instead of sticking to the top while reading.
          VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
            MemoraSectionPicker(
              items: MeetingDetailSection.allCases,
              selection: Binding(get: { selectedSection }, set: { section in
                guard section != selectedSection else { return }
                // A shorter section has no content at the old offset.
                withTransaction(Transaction(animation: nil)) {
                  proxy.scrollTo(ScrollTarget.top, anchor: .top)
                  selectedSection = section
                }
              }),
              title: \.label
            )
            .padding(.bottom, MemoraSpacing.sm)
            .memoraEnter()

            VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
              sectionContent(meeting, proxy: proxy)
              // Ask AI suggestions need a real generated summary, not a
              // processing notice or placeholder stored while waiting.
              if selectedSection == .summary, meeting.status == .ready,
                 !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                MeetingQuestionSuggestionsView(meetingID: meeting.id)
              }
            }
            .memoraSwitchFade(on: selectedSection)
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .frame(maxWidth: .infinity)
        // Room to scroll the last section clear of the floating AI composer.
        .padding(.bottom, reservesFooter ? MemoraSpacing.lg : model.bottomContentClearance)
      }
      .memoraTracksCover(height: $coverHeight, isVisible: $isCoverVisible)
      .memoraReadingAppear()
      // Stays in reach while the list jumps from one match to the next.
      .safeAreaInset(edge: .top, spacing: 0) {
        if selectedSection == .transcript, let search = Binding($transcriptSearch) {
          transcriptSearchBar(search, meeting: meeting)
        }
      }
      .onAppear {
        if let meeting = model.meeting(id: meetingID), !didApplyInitialPlayback, let start = initialPlaybackStart {
          didApplyInitialPlayback = true
          applyPlaybackRequest(start, meeting: meeting)
        }
      }
      .onChange(of: pendingScrollSegmentID) { _, id in
        guard let id else { return }
        Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(150))
          guard !Task.isCancelled else { return }
          withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
            proxy.scrollTo(id, anchor: .center)
          }
          if pendingScrollSegmentID == id { pendingScrollSegmentID = nil }
        }
      }
      #if DEBUG
      .task(id: DebugUIPreview.requested) {
        if let meeting = model.meeting(id: meetingID) {
          await runDebugScrollPreview(meeting: meeting, proxy: proxy)
        }
      }
      #endif
      // At larger text sizes the reading viewport ends above the
      // measured composer, so controls remain reachable while scrolling.
      .padding(.bottom, reservesFooter ? model.bottomControlsHeight : 0)
      .scrollFocusedEditorAboveKeyboard(in: proxy)
      .background(MemoraPalette.background)
    }
  }

  private func transcriptSearchBar(_ search: Binding<TranscriptSearch>, meeting: Meeting) -> some View {
    TranscriptSearchBar(search: search) {
      transcriptSearch = nil
      focusedSegmentID = nil
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.sm)
    .onChange(of: search.wrappedValue.query) { transcriptSearch?.update(in: meeting.transcript) }
    .onChange(of: search.wrappedValue.current) { _, id in
      focusedSegmentID = id
      pendingScrollSegmentID = id
    }
  }

  private enum ScrollTarget: Hashable {
    case top
  }

  private func durationText(_ meeting: Meeting) -> String {
    meeting.duration == 0 ? String(localized: "時間不明", comment: "Audio duration could not be read")
      : MemoraFormat.durationLabel(meeting.duration)
  }

  /// The bottom of the cover: the folder on the left, the faces on the right.
  @ViewBuilder
  private func identityRow(_ meeting: Meeting) -> some View {
    let hasPeople = !model.participants(in: meeting.id).isEmpty
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
      : AnyLayout(HStackLayout(alignment: .center, spacing: MemoraSpacing.lg))
    layout {
      folderRow(meeting)
      if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
      if hasPeople { participantsRow(meeting) }
    }
  }

  private func participantsRow(_ meeting: Meeting) -> some View {
    let people = model.participants(in: meeting.id)
    let names = people.map(\.name).joined(separator: "、")
    return Menu {
      ForEach(people) { person in
        Button(person.name) { openPerson(person.id) }
      }
      Divider()
      Button("参加者を直す", icon: .personBadgePlus) { isAddingPeople = true }
    } label: {
      HStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
        if typeSize.isAccessibilitySize {
          Text(names)
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
            .fixedSize(horizontal: false, vertical: true)
        } else {
          ForEach(people.prefix(4)) { person in
            PersonAvatar(name: person.name, size: 30, photoData: person.photoData)
          }
          if people.count > 4 {
            Text("+\(people.count - 4)")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
          }
        }
      }
      .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("参加者、\(names)")
    .accessibilityHint("人のページを開くか、参加者を直します")
  }

  /// From a sheet, the page opens behind it, so the sheet goes first.
  private func openPerson(_ id: UUID) {
    if let leaveSheet { leaveSheet() } else if isSheetRoot { dismiss() }
    model.push(.person(id))
  }

  private func copyLink(_ meeting: Meeting) {
    guard let url = MeetingLink.url(for: meeting.id) else { return }
    UIPasteboard.general.string = url.absoluteString
    statusAlert = StatusAlert(title: "このiPhoneのノートへのリンク", message: "コピーしました。このリンクは、このiPhoneのMemoraでのみ開けます。")
  }

  private func sharePDF(_ meeting: Meeting) {
    let workspaceID = model.currentTeamID
    let generation = model.aiWorkspaceGeneration
    let tasks = model.tasks.filter { $0.meetingID == meeting.id }
    let band = DocumentPDFRenderer.Band(tone: model.tone(for: meeting))
    pdfExport.start(isCurrent: {
      model.currentTeamID == workspaceID && model.aiWorkspaceGeneration == generation
        && !model.isRestoring && !model.isStoreProtected
        && model.meeting(id: meeting.id) == meeting
        && model.tasks.filter { $0.meetingID == meeting.id } == tasks
    }, operation: { progress in
      try await MeetingPDF.write(meeting: meeting, tasks: tasks, band: band, onProgress: progress)
    }, completed: { url in
      InteractionFeedback.shared.send(.success)
      sharedPDFURL = url
      sharePayload = SharePayload(items: [url])
    }, failed: { message in
      statusAlert = StatusAlert(title: "PDFを作成できませんでした", message: message)
    })
  }

  private func cleanUpSharedFiles() {
    if let sharedPDFURL { ArtifactExportFile.removeTemporary([sharedPDFURL]) }
    sharedPDFURL = nil
  }

  private func saveToNotion(_ meeting: Meeting) {
    guard !isSavingToNotion, let context = LocalImportContext(in: model) else { return }
    isSavingToNotion = true
    Task {
      defer { isSavingToNotion = false }
      do {
        let outcome = try await model.saveMeetingToNotion(meeting.id, environment: .live)
        guard context.isCurrent(in: model) else { return }
        statusAlert = StatusAlert(
          title: "Notion",
          message: "Notionに保存しました。",
          linkURL: outcome.pageURL
        )
      } catch let partial as NotionService.PartialPageFailure {
        guard context.isCurrent(in: model) else { return }
        statusAlert = StatusAlert(
          title: "Notion",
          message: partial.message,
          linkURL: partial.pageURL
        )
      } catch NotionService.Failure.unknownOutcome {
        guard context.isCurrent(in: model) else { return }
        // The page may or may not exist; sending again could make a duplicate.
        statusAlert = StatusAlert(
          title: "Notion",
          message: "保存できたか確認できませんでした。重複を避けるため自動では再送しません。Notionを開いて確認してください。"
        )
      } catch NotionService.Failure.authorizationChanged {
        guard context.isCurrent(in: model) else { return }
        statusAlert = StatusAlert(title: "Notion", message: RecordAccessPolicy.refusal)
      } catch {
        guard context.isCurrent(in: model) else { return }
        statusAlert = StatusAlert(
          title: "Notion",
          message: "Notionに保存できませんでした。設定のトークンと保存先を確認してください。"
        )
      }
    }
  }

  #if DEBUG
  /// Internal evidence hook: drives the real transcript scroll view to a
  /// scrolled state or through a short scroll so a simulator recording can show
  /// the header material without a user gesture. Never runs in Release.
  private func runDebugScrollPreview(meeting: Meeting, proxy: ScrollViewProxy) async {
    guard let preview = DebugUIPreview.requested,
          preview.hasPrefix("detail-scroll") || preview.hasPrefix("transcript-long") else { return }
    try? await Task.sleep(for: .seconds(5))
    selectedSection = .transcript
    guard preview != "transcript-long" else { return }
    try? await Task.sleep(for: .milliseconds(450))
    let segments = model.meeting(id: meetingID)?.transcript ?? []
    guard let first = segments.first?.id else { return }
    let target = segments[min(2, segments.count - 1)].id
    switch preview {
    case "detail-scroll-pinned", "transcript-long-pinned":
      withTransaction(Transaction(animation: nil)) { proxy.scrollTo(target, anchor: .top) }
    case "detail-scroll-video":
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.6)) { proxy.scrollTo(target, anchor: .top) }
      try? await Task.sleep(for: .seconds(2.4))
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 1.5)) { proxy.scrollTo(first, anchor: .top) }
    default:
      break
    }
  }
  #endif

  /// Brings the detail to its transcript at a time: plays from there when the
  /// record has audio, and otherwise just highlights the line so the source is
  /// still identifiable.
  private func applyPlaybackRequest(_ time: TimeInterval?, meeting: Meeting, segmentID: UUID? = nil) {
    selectedSection = meeting.transcript.isEmpty ? .summary : .transcript
    if !meeting.transcript.isEmpty { readsWhileWorking = true }
    // An untimed reference can still focus its exact transcript segment.
    if let time, meeting.hasPlaybackAudio && !model.isRecording {
      player.seek(to: time)
      player.play()
    }
    guard let segment = segmentID.flatMap({ id in meeting.transcript.first { $0.id == id } })
      ?? time.flatMap({ time in meeting.transcript.last { $0.timestamp <= time } }) else { return }
    focusedSegmentID = segment.id
    pendingScrollSegmentID = segment.id
  }

  @ViewBuilder
  private func sectionContent(_ meeting: Meeting, proxy: ScrollViewProxy) -> some View {
    switch selectedSection {
    case .summary:
      switch meeting.status {
      case .waitingForTranscription:
        NoteWaitingStateView(
          drawing: "stt-ready",
          title: "文字起こし前",
          message: "だれが何を話したか、読めるようにします",
          primaryTitle: "文字起こしする",
          primaryAction: { model.startTranscription(meeting.id) }
        )
        .padding(.top, MemoraSpacing.xl)
        insightContent(meeting, proxy: proxy)
      case .waitingForSummary:
        let pendingJob = model.pendingSummaryJobs.first { $0.meetingID == meeting.id }
        if pendingJob?.requiresUserRetry == true {
          stoppedSummaryState(meeting)
          insightContent(meeting, proxy: proxy)
        } else if pendingJob != nil {
          NoteWaitingStateView(
            drawing: "sum-wait",
            title: "要約待ち",
            message: "順番が来たら始まります",
            primaryTitle: nil,
            primaryAction: nil,
            secondaryTitle: nil,
            secondaryAction: nil
          )
          .padding(.top, MemoraSpacing.xl)
        } else {
          NoteWaitingStateView(
            drawing: "sum-ready",
            title: "要約前",
            message: "決まったことと、次にすることをまとめます",
            primaryTitle: "要約する",
            primaryAction: { isSummaryGenerationPresented = true }
          )
          .padding(.top, MemoraSpacing.xl)
          insightContent(meeting, proxy: proxy)
        }
      case .importing, .transcribing, .organizing:
        VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
          if let preview = model.liveSummaryPreviews[meeting.id] {
            SummaryStreamingView(text: preview)
          } else {
            ProcessingOverview(meeting: meeting)
          }
          insightContent(meeting, proxy: proxy)
        }
      case .failed(let message):
        if meeting.transcript.isEmpty {
          FailureOverview(message: message, retry: {
            retryFailedStep(meeting)
          }, showsSummaryDiagnostics: false,
             showsRecordingRemains: meeting.hasAudioFiles || meeting.hasPlaybackAudio,
             hasAudio: meeting.hasPlaybackAudio, isPlaying: player.isPlaying,
             onPlayAudio: meeting.hasPlaybackAudio ? { player.toggle() } : nil)
        } else {
          stoppedSummaryState(meeting)
        }
        insightContent(meeting, proxy: proxy)
      case .partialFailure:
        stoppedSummaryState(meeting)
        insightContent(meeting, proxy: proxy)
      case .ready:
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          if !followUps.isEmpty { TaskFollowUpSection(meetingID: meeting.id, followUps: $followUps) }
          MeetingOwnTasksStrip(meetingID: meeting.id)
          MeetingVoicePrompt(meetingID: meeting.id)
        }
        .onGeometryChange(for: Bool.self) { $0.size.height < 1 } action: { isTopStripEmpty = $0 }
        // The transcript is read once per note and task change, not on every redraw.
        .task(id: "\(meeting.id)-\(model.tasksRevision)") { followUps = model.taskFollowUps(in: meeting.id) }
        // Neither has something to say for most notes; then no gap stays behind.
        .padding(.bottom, isTopStripEmpty ? -MemoraSpacing.xxl : 0)
        insightContent(meeting, proxy: proxy)
      }
    case .transcript:
      MeetingTranscriptContent(
        meeting: meeting,
        player: meeting.hasPlaybackAudio ? player : nil,
        focusedSegmentID: focusedSegmentID
      )
      .environment(\.transcriptSearchQuery, transcriptSearch?.query ?? "")
    case .notes:
      MeetingNotesContent(meetingID: meeting.id)
    }
  }

  private func stoppedSummaryState(_ meeting: Meeting) -> some View {
    let hasTranscript = !meeting.transcript.isEmpty
    let hasAudio = meeting.hasAudioFiles || meeting.hasPlaybackAudio
    // Why it stopped comes first: a missing key or no connection needs a
    // different next step than simply pressing the button again.
    let reason: String? = switch meeting.status {
    case .failed(let message), .partialFailure(let message): message
    default: nil
    }
    let kept: String = {
      if hasAudio, hasTranscript { return "録音と文字起こしは残っています" }
      if hasTranscript { return "文字起こしは残っています" }
      if hasAudio { return "録音は残っています" }
      return "要約はまだありません"
    }()
    let message = [reason, kept].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
    return NoteWaitingStateView(
      drawing: "sum-stop",
      title: "要約が止まりました",
      message: message,
      primaryTitle: "もう一度要約する",
      primaryAction: { retryFailedStep(meeting) },
      secondaryTitle: hasTranscript ? "文字起こしを読む" : nil,
      secondaryAction: hasTranscript ? {
        selectedSection = .transcript
        readsWhileWorking = true
      } : nil
    )
    .padding(.top, MemoraSpacing.xl)
  }

  /// A record that already has its transcript failed at the summary, so the
  /// retry reopens the summary choice rather than transcribing again.
  private func retryFailedStep(_ meeting: Meeting) {
    if meeting.transcript.isEmpty {
      model.retryProcessing(meeting.id)
    } else {
      isSummaryGenerationPresented = true
    }
  }

  private func aiEditField(_ meeting: Meeting) -> RecordAIEdit.Field? {
    switch selectedSection {
    case .summary:
      RecordAIEdit.Field.summary.isEditable(in: meeting) ? .summary : nil
    case .notes:
      .notes
    case .transcript:
      nil
    }
  }

  /// The cover. When the summary has one sentence worth saying first, the name
  /// steps back and that sentence leads; the folder is changed from the menu.
  private func meetingHeader(_ meeting: Meeting) -> some View {
    let presentation = coverPresentation(meeting)
    return Group {
      if let presentation, let line = presentation.line {
        NoteCoverSummary(
          meeting: meeting,
          details: coverDetails(meeting),
          line: line,
          note: presentation.note,
          view: presentation.views.first.flatMap { SummaryViewPlacement.fitsCover($0) ? $0 : nil },
          showPerson: { openPerson($0) },
          showPeople: { isAddingPeople = true }
        )
        .padding(.bottom, MemoraSpacing.xl)
      } else {
        plainHeader(meeting)
          .padding(.bottom, MemoraSpacing.sm)
      }
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .padding(.top, MemoraSpacing.xs)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCover(model.tone(for: meeting))
    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
      if coverHeight != height { coverHeight = height }
    }
    // The cover reaches both edges of the screen.
    .padding(.horizontal, -MemoraSpacing.screen)
  }

  /// Only a finished summary may speak on the cover.
  private func coverPresentation(_ meeting: Meeting) -> SummaryPresentation? {
    guard !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return meeting.activeSummaryVersion?.presentation
  }

  private func coverDetails(_ meeting: Meeting) -> String {
    let folder = meeting.folderIDs.compactMap { model.space(id: $0)?.name }.first
    return [MinutesDateFormat.shortDateTime(meeting.recordingDate), durationText(meeting), folder,
            meeting.hasAudioFiles || SampleContent.isSample(meetingID: meeting.id) ? nil : "音声なし"]
      .compactMap { $0 }.joined(separator: " · ")
  }

  private func plainHeader(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(meeting.displayTitle)
          .memoraCalmTitle(34)
          .memoraTitleReveal()
          .memoraSavedLine(justSavedMeetingID == meeting.id) {
            if justSavedMeetingID == meeting.id { justSavedMeetingID = nil }
          }
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
        if showsFinishedFlash {
          MemoraFinishingSpinner(isFinished: true, size: 16)
            .accessibilityHidden(true)
        }
      }

      Text([MinutesDateFormat.shortDateTime(meeting.createdAt), durationText(meeting)].joined(separator: " · "))
        .font(MemoraTypography.secondary)
        .foregroundStyle(.memoraQuiet)
        .fixedSize(horizontal: false, vertical: true)
        .memoraEnter()

      if SampleContent.isSample(meetingID: meeting.id) {
        if !meeting.displayTitle.contains("（サンプル）") { SampleTag() }
      }

      if !meeting.hasAudioFiles, !SampleContent.isSample(meetingID: meeting.id) {
        Label("音声なし", icon: .waveformSlash)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
      }

      identityRow(meeting)
        .memoraEnter()
        .padding(.top, MemoraSpacing.lg)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// The folder is part of the document, not a setting hidden in a menu. It
  /// shows the whole path when the folder is nested, and one tap changes it.
  private func folderRow(_ meeting: Meeting) -> some View {
    let placements = meeting.folderIDs.compactMap { model.space(id: $0) }
    let title = placements.first.map { model.folderLocationName($0.id) } ?? "未分類"
    return Button {
      isChoosingSpace = true
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        HStack(spacing: MemoraSpacing.sm) {
          MemoraFolderGlyph(symbol: FolderIcon.resolve(placements.first?.symbol ?? "").rawValue, size: 22)
          Text(title)
            .font(MemoraTypography.secondary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .fixedSize(horizontal: false, vertical: true)
        }
        if placements.count > 1 {
          Text("ほか\(placements.count - 1)件のフォルダにもあります")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("保存先 \(title)")
    .accessibilityHint("保存先のフォルダを変更します")
  }

  @ViewBuilder
  private func insightContent(_ meeting: Meeting, proxy: ScrollViewProxy) -> some View {
    // Offered only when the records give a reason; otherwise nothing shows.
    let suggestions = model.projectSuggestions(for: meeting)
    // A note with a cover already lists its decisions, open questions and
    // homework, so only what changed against an earlier note is added below.
    let allChanges = model.meetingKnowledgeDiff(for: meeting)
    let diff = coverPresentation(meeting) == nil ? allChanges : allChanges.withoutNewItems
    let tasks = model.tasksShown(inMeeting: meeting.id)
    let projection = SummaryBodyProjection.make(markdown: meeting.summary, meeting: meeting, tasks: tasks)
    let displayMarkdown = projection.hasHiddenSections ? projection.displayMarkdown : meeting.summary
    let hasSummaryText = !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let showsSummaryBody: Bool = {
      if hasSummaryText { return true }
      switch meeting.status {
      case .ready, .partialFailure: return true
      default: return false
      }
    }()

    if let presentation = coverPresentation(meeting) {
      noteSummary(meeting, presentation: presentation, projection: projection, proxy: proxy)
    } else {
      if showsSummaryBody {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          // A generated document reads and edits at body size; a short summary
          // keeps its large single-text look. Duplicate sections hidden in the
          // display are merged back into every saved body edit.
          let isDocument = MarkdownBlockParser.hasBlockStructure(displayMarkdown)
          InlineMarkdownEditor(
            text: displayMarkdown,
            placeholder: "要約を追加",
            font: MemoraTypography.readingBody,
            minHeight: isDocument ? 320 : 120,
            rendersBlocks: true,
            draftKey: "meeting.\(meeting.id).summary",
            animatesReading: true,
            hidesDocumentTitle: true,
            onCommit: { edited in
              let merged = projection.merging(editedDisplay: edited)
              return await model.updateMeetingSummary(meeting.id, summary: merged)
            }
          )
        }
        .memoraCompletionReveal(revision: meeting.activeSummaryVersionID)
        .memoraEnter()
      }

      structuredSummary(meeting)
        .memoraEnter()
    }

    if !diff.isEmpty {
      MeetingKnowledgeDiffSection(diff: diff) { sourceID, time in
        model.push(.meetingCitation(sourceID, time ?? 0))
      }
    }
    if !suggestions.isEmpty {
      ProjectSuggestionCard(meeting: meeting, suggestions: suggestions)
        .transition(.opacity)
    }

    if FeatureFlags.isInlineSummaryPosterEnabled,
       !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      MeetingSummaryPosterEntry(meetingID: meeting.id)
    }
  }

  /// A summary with a cover: what the note holds, the whole in a few lines,
  /// then the lists, then what was talked about. The text around the lists is
  /// still the one summary document, edited where it is read.
  private func noteSummary(_ meeting: Meeting, presentation: SummaryPresentation,
                           projection: SummaryBodyProjection, proxy: ScrollViewProxy) -> some View {
    let tone = model.tone(for: meeting)
    let details = SummaryNoteDetails.make(for: meeting)
    let places = SummaryViewPlacement.make(presentation, statements: meeting.decisions + meeting.openQuestions, details: details)
    let tasks = model.tasksShown(inMeeting: meeting.id)
    let parts = projection.displayParts
    let chips = [
      NoteContentChips.Chip(target: .decisions, title: "決まった", count: meeting.decisions.count),
      NoteContentChips.Chip(target: .tasks, title: "宿題", count: tasks.count),
      NoteContentChips.Chip(target: .questions, title: "まだ", count: meeting.openQuestions.count),
      NoteContentChips.Chip(target: .talk, title: "話題", count: details.topicCount)
    ].filter { $0.count > 0 }
    return Group {
      if chips.count > 1 {
        NoteContentChips(chips: chips) { target in
          // The person's own homework is already at the top of the note.
          let isAbove = target == .tasks && model.tasksBelowOwnStrip(inMeeting: meeting.id).isEmpty
          withAnimation(reduceMotion ? nil : MemoraMotion.screen) {
            if isAbove { proxy.scrollTo(ScrollTarget.top, anchor: .top) } else { proxy.scrollTo(target, anchor: .top) }
          }
        }
        .memoraEnter()
      }

      if SummaryBodyProjection.hasWords(parts.lead) {
        summaryPart(meeting, text: parts.lead, key: "lead", details: SummaryNoteDetails()) { projection.merging(editedLead: $0) }
      }

      if !showsLocalPlaybackBar, !isSheetRoot {
        NoteContinuationRow(meetingID: meeting.id)
      }

      ForEach(places.opening) { view in
        SummaryViewBlock(view: view, meetingID: meeting.id, tone: tone)
          .memoraEnter()
      }

      ForEach(meeting.summarySectionOrder, id: \.self) { key in
        switch key {
        case .decisions:
          if !meeting.decisions.isEmpty {
            statements(meeting, title: MeetingInsightSection.decisions.title, items: meeting.decisions,
                       details: details, places: places, tone: tone)
              .id(NoteContentTarget.decisions)
          }
        case .tasks:
          if !model.tasksBelowOwnStrip(inMeeting: meeting.id).isEmpty {
            tasksSummary(meeting)
              .id(NoteContentTarget.tasks)
          }
        case .questions:
          if !meeting.openQuestions.isEmpty {
            statements(meeting, title: MeetingInsightSection.openQuestions.title, items: meeting.openQuestions,
                       details: details, places: places, tone: tone)
              .id(NoteContentTarget.questions)
          }
        }
      }

      if !parts.rest.isEmpty {
        VStack(alignment: .leading, spacing: 0) {
          sectionTitle("話したこと")
          summaryPart(meeting, text: parts.rest, key: "talk", details: details) { projection.merging(editedRest: $0) }
        }
        .id(NoteContentTarget.talk)
      }

      if !presentation.figures.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          sectionTitle("出てきた数と日")
          NoteFiguresSection(meetingID: meeting.id, figures: presentation.figures, tone: tone)
        }
        .id(NoteContentTarget.figures)
      }

      if !details.missing.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          sectionTitle("まだ聞いていないこと")
          ForEach(details.missing, id: \.self) { item in
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text("•")
                .foregroundStyle(MemoraPalette.textSecondary)
                .accessibilityHidden(true)
              Text(item)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(MemoraTypography.readingBody)
          }
        }
      }
    }
  }

  private func sectionTitle(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.sectionHeading)
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
  }

  private func statements(_ meeting: Meeting, title: String, items: [String], details: SummaryNoteDetails,
                          places: SummaryViewPlacement, tone: MemoraTone) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionTitle(title)
      NoteStatementList(meetingID: meeting.id, statements: items, details: details,
                        pictures: places.attached, tone: tone, speakers: details.speakers)
    }
  }

  /// One half of the summary document. Its edits go back into the whole.
  private func summaryPart(_ meeting: Meeting, text: String, key: String, details: SummaryNoteDetails,
                           merge: @escaping (String) -> String) -> some View {
    InlineMarkdownEditor(
      text: text,
      placeholder: "要約を追加",
      font: MemoraTypography.readingBody,
      minHeight: 120,
      rendersBlocks: true,
      draftKey: "meeting.\(meeting.id).summary.\(key)",
      animatesReading: true,
      hidesDocumentTitle: true,
      headingSources: details.headings,
      onOpenHeadingSource: { source in model.openTranscript(of: meeting.id, at: source.segmentID) },
      speakers: details.voices,
      onCommit: { edited in await model.updateMeetingSummary(meeting.id, summary: merge(edited)) }
    )
    .memoraCompletionReveal(revision: meeting.activeSummaryVersionID)
    .memoraEnter()
  }

  @ViewBuilder
  private func structuredSummary(_ meeting: Meeting) -> some View {
    let tasks = model.tasksBelowOwnStrip(inMeeting: meeting.id)
    if !meeting.decisions.isEmpty || !tasks.isEmpty || !meeting.openQuestions.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
        ForEach(meeting.summarySectionOrder, id: \.self) { key in
          switch key {
          case .decisions:
            if !meeting.decisions.isEmpty { decisionsSummary(meeting) }
          case .tasks:
            if !tasks.isEmpty { tasksSummary(meeting) }
          case .questions:
            if !meeting.openQuestions.isEmpty { questionsSummary(meeting) }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func decisionsSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(MeetingInsightSection.decisions.title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .memoraEnter()
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(Array(meeting.decisions.enumerated()), id: \.offset) { index, item in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("\(index + 1)")
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(minWidth: MemoraSpacing.md, alignment: .leading)
              .accessibilityHidden(true)
            Text(InlineMarkdownEditor.attributed(item))
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .memoraEnter()
        }
      }
    }
  }

  private func tasksSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(MeetingInsightSection.tasks.title)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: MemoraSpacing.sm)
        Button("追加") {
          isAddingTask = true
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
        .buttonStyle(.plain)
        .accessibilityLabel("タスクを追加")
        .accessibilityIdentifier("meeting.tasks.add")
        .accessibilityHint("この会議に関連するタスクを作成します")
      }
      .memoraEnter()
      MeetingTasksSection(meetingID: meeting.id)
        .memoraEnter()
    }
  }

  private func questionsSummary(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(MeetingInsightSection.openQuestions.title)
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .memoraEnter()
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(meeting.openQuestions, id: \.self) { question in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Text("·")
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
            Text(InlineMarkdownEditor.attributed(question))
              .font(MemoraTypography.readingBody)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .memoraEnter()
        }
      }
    }
  }
}
