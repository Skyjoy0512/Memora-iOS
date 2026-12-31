import SwiftUI

extension MeetingDetailView {
  // MARK: - Waiting and failure

  func isWorking(_ status: MeetingStatus) -> Bool {
    switch status {
    case .importing, .transcribing, .organizing: true
    default: false
    }
  }

  /// Anything the person can already read or listen back to by place. A failed
  /// step never hides it.
  func hasReadableContent(_ meeting: Meeting) -> Bool {
    !meeting.transcript.isEmpty
      || !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || meeting.photoFileNames?.isEmpty == false
      || !meeting.recordingMarkers.isEmpty
  }

  /// The tall cover is for a record whose first summary is still to come.
  /// Making a summary again keeps the current one on the screen.
  func coversWhileWorking(_ meeting: Meeting) -> Bool {
    isWorking(meeting.status) && !readsWhileWorking
      && meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// While the record is being made, or when it failed, its cover grows over the
  /// whole page. It folds back to the ordinary height when the text is ready.
  func coverPage<Content: View>(_ meeting: Meeting, fill: Double? = nil,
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

  func waitingFill(_ meeting: Meeting) -> Double? {
    if case .importing(let progress) = meeting.status { return progress }
    return nil
  }

  func waitingPage(_ meeting: Meeting) -> some View {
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
  func transcribingPage(_ meeting: Meeting, progress: TranscriptionProgress) -> some View {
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

  func waitingHeader(_ meeting: Meeting) -> some View {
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
  func waitingBody(_ meeting: Meeting) -> some View {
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

  func waitingLabel(_ status: MeetingStatus) -> String {
    switch status {
    case .transcribing: "文字起こし中"
    case .organizing: "要約中"
    case .importing: "取り込み中"
    default: "準備しています"
    }
  }

  func waitingDrawing(_ status: MeetingStatus) -> MemoraFramePlayer.Drawing {
    if case .organizing = status { return .summarizing }
    return .transcribing
  }

  func waitsForSummary(_ status: MeetingStatus) -> Bool {
    if case .organizing = status { return true }
    return false
  }

  func failurePage(_ meeting: Meeting, message: String) -> some View {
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

  func returnHome() {
    let origin = detailTab ?? model.selectedTab
    switch origin {
    case .home: model.homePath = []
    case .library: model.libraryPath = []
    case .journal: model.journalPath = []
    case .askAI: model.libraryPath = []
    }
    model.selectedTab = .home
  }

  func noteIfOpenedFromSave(_ meeting: Meeting) {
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

  func showFinishedMoment() {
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
  func overflowMenu(_ meeting: Meeting, includesShareAndPlayback: Bool) -> some View {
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
}
