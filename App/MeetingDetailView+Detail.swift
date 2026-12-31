import SwiftUI

extension MeetingDetailView {
  // MARK: - Detail

  @ViewBuilder
  func detailPage(_ meeting: Meeting, reservesFooter: Bool) -> some View {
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
        if selectedSection == .transcript, let current = transcriptSearch {
          transcriptSearchBar(Binding(
            get: { transcriptSearch ?? current },
            set: { transcriptSearch = $0 }
          ), meeting: meeting)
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

  func transcriptSearchBar(_ search: Binding<TranscriptSearch>, meeting: Meeting) -> some View {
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

  enum ScrollTarget: Hashable {
    case top
  }

  func durationText(_ meeting: Meeting) -> String {
    meeting.duration == 0 ? String(localized: "時間不明", comment: "Audio duration could not be read")
      : MemoraFormat.durationLabel(meeting.duration)
  }

  /// The bottom of the cover: the folder on the left, the faces on the right.
  @ViewBuilder
  func identityRow(_ meeting: Meeting) -> some View {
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

  func participantsRow(_ meeting: Meeting) -> some View {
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
  func openPerson(_ id: UUID) {
    if let leaveSheet { leaveSheet() } else if isSheetRoot { dismiss() }
    model.push(.person(id))
  }

  func copyLink(_ meeting: Meeting) {
    guard let url = MeetingLink.url(for: meeting.id) else { return }
    UIPasteboard.general.string = url.absoluteString
    statusAlert = StatusAlert(title: "このiPhoneのノートへのリンク", message: "コピーしました。このリンクは、このiPhoneのMemoraでのみ開けます。")
  }

  func sharePDF(_ meeting: Meeting) {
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

  func cleanUpSharedFiles() {
    if let sharedPDFURL { ArtifactExportFile.removeTemporary([sharedPDFURL]) }
    sharedPDFURL = nil
  }

  func saveToNotion(_ meeting: Meeting) {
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
  func runDebugScrollPreview(meeting: Meeting, proxy: ScrollViewProxy) async {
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
  func applyPlaybackRequest(_ time: TimeInterval?, meeting: Meeting, segmentID: UUID? = nil) {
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
  func sectionContent(_ meeting: Meeting, proxy: ScrollViewProxy) -> some View {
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

  func stoppedSummaryState(_ meeting: Meeting) -> some View {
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
  func retryFailedStep(_ meeting: Meeting) {
    if meeting.transcript.isEmpty {
      model.retryProcessing(meeting.id)
    } else {
      isSummaryGenerationPresented = true
    }
  }

  func aiEditField(_ meeting: Meeting) -> RecordAIEdit.Field? {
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
  func meetingHeader(_ meeting: Meeting) -> some View {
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
  func coverPresentation(_ meeting: Meeting) -> SummaryPresentation? {
    guard !meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
    return meeting.activeSummaryVersion?.presentation
  }

  func coverDetails(_ meeting: Meeting) -> String {
    let folder = meeting.folderIDs.compactMap { model.space(id: $0)?.name }.first
    return [MinutesDateFormat.shortDateTime(meeting.recordingDate), durationText(meeting), folder,
            meeting.hasAudioFiles || SampleContent.isSample(meetingID: meeting.id) ? nil : "音声なし"]
      .compactMap { $0 }.joined(separator: " · ")
  }

  func plainHeader(_ meeting: Meeting) -> some View {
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
  func folderRow(_ meeting: Meeting) -> some View {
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
}
