import SwiftUI

struct ContentView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var appLock = AppLockService()
  @State private var showsWhatsNew = false
  @State private var previewLegalDocument: LegalDocument?
  #if DEBUG
  @State private var previewBridge = false
  @State private var previewBridgeShare = false
  @State private var previewDeviceFlow = false
  @State private var previewDeviceState: OmiPairingManager.ConnectionState = .idle
  @State private var previewDeviceDetailFlow = false
  @State private var previewDeviceDetailManager: OmiPairingManager?
  @State private var previewIntelligenceMotionLab = false
  @State private var previewCloudConsent = false
  #endif
  @AppStorage("memora.appearance") private var appearance = AppearancePreference.migrate()

  var body: some View {
    @Bindable var model = model

    RootTabView()
      .transition(.opacity)
    .accessibilityHidden(model.isImporting || appLock.isLocked || appLock.isCovered)
    .sheet(isPresented: $model.isCapturePresented, onDismiss: {
      model.completeCaptureDismissal()
    }) {
      CaptureSessionView()
    }
    .sheet(isPresented: $model.isSettingsPresented, onDismiss: {
      model.settingsPath = []
    }) {
      SettingsView()
    }
    .sheet(isPresented: $showsWhatsNew, onDismiss: { WhatsNewSheet.markSeen() }) {
      WhatsNewSheet()
    }
    #if DEBUG
    .fullScreenCover(isPresented: $previewIntelligenceMotionLab) {
      IntelligenceMotionLab()
    }
    #endif
    .fullScreenCover(isPresented: $model.isAuthPresented) {
      AuthView()
    }
    .sheet(isPresented: $model.isPaywallPresented) {
      PaywallView()
    }
    .overlay {
      if model.isImporting {
        ImportProgressOverlay(progress: model.importProgress)
          .transition(.opacity)
      }
    }
    .overlay { lockOverlay }
    .onAppear {
      appLock.lockIfEnabled()
      model.isWatchImportLocked = appLock.isLocked
      if model.isFreshInstall { WhatsNewSheet.markSeen() }
      presentWhatsNewIfReady()
    }
    .onChange(of: appLock.isLocked) { _, locked in
      model.isWatchImportLocked = locked
      if !locked { Task { await model.processPendingWatchAudioImports() } }
    }
    .onChange(of: whatsNewEligible) { _, eligible in
      if eligible { presentWhatsNewIfReady() }
    }
    .modifier(WidgetSnapshotUpdates())
    .modifier(DebugUIFixturePresenter())
    .task {
      model.runDeferredStartupMaintenance()
      await model.resumeAfterProtectedDataAvailable()
      await WeeklyBackupService.exportIfDue(model: model)
      model.resumePendingSummariesIfNeeded()
      await model.refreshWidgetSnapshot()
      #if DEBUG
      switch DebugUIPreview.requested {
      case "ai-model-fixture":
        let fixtures = [
          RegisteredLLM(id: UUID(uuidString: "A8E50000-0000-4000-8000-000000001001")!,
            provider: .openAI, modelID: "gpt-5", name: "GPT-5",
            credentialAccount: "preview.ready.openAI"),
          RegisteredLLM(id: UUID(uuidString: "A8E50000-0000-4000-8000-000000001002")!,
            provider: .anthropic, modelID: "claude-sonnet-4", name: "Claude Sonnet 4",
            credentialAccount: "preview.ready.anthropic"),
          RegisteredLLM(id: UUID(uuidString: "A8E50000-0000-4000-8000-000000001003")!,
            provider: .google, modelID: "gemini-2.5-pro", name: "Gemini 2.5 Pro",
            credentialAccount: "preview.missing.google")
        ]
        for fixture in fixtures { _ = model.registeredLLMs.save(fixture) }
        model.registeredLLMs.select(nil)
      case "intelligence-motion-lab":
        previewIntelligenceMotionLab = true
      case "cloud-consent":
        previewCloudConsent = true
      case "file-icons":
        _ = model.addFileIconReviewSamples()
      case "file-icons-attachment":
        _ = model.addFileIconReviewSamples()
        if let directory = try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
          appropriateFor: nil, create: true).appendingPathComponent("AIAttachments", isDirectory: true) {
          try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
          let file = directory.appendingPathComponent("review-notes.txt")
          try? Data("表示確認用の見本です。".utf8).write(to: file, options: .atomic)
          model.composerAttachment = AIAttachment(id: FileIconReviewSamples.id(31),
            name: "メモ（サンプル）.txt", url: file)
        }
        model.selectedTab = .askAI
      case "askai-motion-idle":
        model.selectedTab = .askAI
      case "askai-motion-thinking":
        previewAskAIMotion(streaming: false)
      case "askai-motion-streaming":
        previewAskAIMotion(streaming: true)
      case "askai-motion-thinking-frozen":
        previewAskAIMotion(streaming: false)
      case "askai-motion-answering-frozen", "askai-motion-finishing-frozen":
        previewAskAIMotion(streaming: true)
      case "askai-motion-long-frozen":
        previewAskAIMotion(streaming: true, long: true)
      case "auth":
        model.isAuthPresented = true
      case "journal-samples":
        _ = model.addScreenReviewSamples()
        model.journalSelectedDate = ScreenReviewSamples.referenceDate
        model.journalMode = .day
        model.selectedTab = .journal
      case "askai-work":
        UserDefaults.standard.set(true, forKey: "memora.askAI.workMode")
        model.selectedTab = .askAI
      case "bridge":
        previewBridge = true
      case "bridge-share":
        previewBridgeShare = true
      case "bridge-sync":
        BridgeShareSettingsStore.shared.update {
          $0.isEnabled = true
          $0.folderSelection = .all
          $0.folderIDs = []
          $0.includeSummaries = true
          $0.includeTranscripts = true
        }
        do {
          try await BridgeStore.shared.enforceSharingPolicy(model: model, force: true)
          NSLog("Bridge mirror sync finished")
        } catch {
          NSLog("Bridge mirror sync failed: %@", error.localizedDescription)
        }
      case "motion-cycle":
        try? await Task.sleep(for: .seconds(1))
        for tab in [RootTab.library, .askAI, .home, .library, .askAI, .home] {
          model.selectedTab = tab
          try? await Task.sleep(for: .milliseconds(700))
        }
      case "detail-scroll-pinned", "detail-scroll-video":
        if let meeting = model.meetings.first(where: {
          ScreenReviewSamples.meetingIDs.contains($0.id) && !$0.transcript.isEmpty
        }) {
          model.selectedTab = .home
          model.homePath = [.meeting(meeting.id)]
        }
      case "transcript-long", "transcript-long-pinned":
        // Debug-only visual fixture: stays in memory for the screenshot and is
        // never persisted back to the store.
        let previewID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F001")!
        let preview = Meeting(id: previewID, title: "00 長時間録音（表示確認用）", createdAt: .now,
          duration: 360_000, source: .recording, status: .ready, summary: "", keyPoints: [],
          decisions: [], openQuestions: [], transcript: [
            TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000F002")!,
              speaker: "田中", speakerIsCertain: true, timestamp: 3_598,
              text: "長時間の録音でも、話者と時刻の位置がそろって読みやすく表示されます。"),
            TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000F003")!,
              speaker: "佐藤（プロダクト企画モデレーター）", speakerIsCertain: true, timestamp: 3_600,
              text: "一時間を超えても、時刻の桁数で本文の位置が動かないことを確認します。"),
            TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000F004")!,
              speaker: "話者3", speakerIsCertain: false, timestamp: 3_661,
              text: "話者が不明な行にも同じ余白と再生位置が使われます。"),
            TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000F005")!,
              speaker: "田中", speakerIsCertain: true, timestamp: 360_000,
              text: "百時間を超える時刻でも折り返さず、同じ列に収まります。")
          ], spaceID: nil)
        if let index = model.meetings.firstIndex(where: { $0.id == previewID }) {
          model.meetings[index] = preview
        } else {
          model.meetings.append(preview)
        }
        model.selectedTab = .home
        model.homePath = [.meeting(previewID)]
      case "tape-empty":
        let previewID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F010")!
        let preview = Meeting(id: previewID, title: "文字起こし未作成（表示確認用）",
          createdAt: ScreenReviewSamples.referenceDate, duration: 90, source: .recording, status: .ready,
          summary: "", keyPoints: [],
          decisions: [], openQuestions: [], transcript: [], spaceID: nil)
        if let index = model.meetings.firstIndex(where: { $0.id == previewID }) {
          model.meetings[index] = preview
        } else {
          model.meetings.append(preview)
        }
        model.selectedTab = .home
        model.homePath = [.meeting(previewID)]
      case "bridge-chat":
        if let bridgeModel = model.registeredLLMs.models.first(where: \.isBridge) {
          model.registeredLLMs.select(bridgeModel.id)
        }
        model.selectedTab = .askAI
      case "bridge-summary-save":
        if let bridgeModel = model.registeredLLMs.models.first(where: \.isBridge),
           let meeting = model.meetings.first(where: { !$0.transcript.isEmpty && SampleContent.isSample(meetingID: $0.id) }) {
          FeatureAIModelStore.shared.set(bridgeModel.id, for: .meetingSummary)
          let configuration = model.summaryConfiguration(for: .registered(bridgeModel.id))
          let submission = SummarySubmissionIntent(
            meetingID: meeting.id,
            inputFingerprint: SummaryJobFingerprint.make(meeting),
            workspaceGeneration: model.aiWorkspaceGeneration,
            engine: configuration.engine, llm: configuration.llm
          )
          let started = model.generateSummary(
            meeting.id, choice: .adaptive, configuration: configuration,
            preferences: model.summaryPreferences, submission: submission
          )
          NSLog("Bridge summary save started: %d meeting %@", started ? 1 : 0, meeting.id.uuidString)
          if started {
            for _ in 0..<120 where model.processing.isActive(meeting.id) {
              try? await Task.sleep(for: .milliseconds(500))
            }
            for _ in 0..<20 where model.knowledgeItems.filter({ $0.sourceIDs.contains(meeting.id) }).isEmpty {
              try? await Task.sleep(for: .milliseconds(500))
            }
            let saved = model.meeting(id: meeting.id)
            let tasks = model.tasks.filter { $0.meetingID == meeting.id }
            let knowledge = model.knowledgeItems.filter { $0.sourceIDs.contains(meeting.id) }
            NSLog("Bridge summary saved length %d decisions %d questions %d tasks %d knowledge %d",
              saved?.summary.count ?? 0, saved?.decisions.count ?? 0,
              saved?.openQuestions.count ?? 0, tasks.count, knowledge.count)
          }
        }
      case "bridge-summary-run":
        if let bridgeModel = model.registeredLLMs.models.first(where: \.isBridge) {
          FeatureAIModelStore.shared.set(bridgeModel.id, for: .meetingSummary)
          let configuration = model.summaryConfiguration(for: model.defaultSummaryEngineChoice)
          NSLog("Feature AI summary engine %@ model %@", String(describing: configuration.engine), configuration.llm.modelID)
          let input = MeetingSummaryInput(
            title: "Bridge summary smoke test",
            date: .now,
            duration: 60,
            participantNames: [],
            transcript: [
              TranscriptSegment(id: UUID(), speaker: "Speaker", speakerIsCertain: true,
                timestamp: 0, text: "We decided to ship the beta on Friday. Tanaka owns the release checklist.")
            ],
            template: .adaptive
          )
          let result = await MeetingSummarizer.summarize(
            input, engine: configuration.engine, llm: configuration.llm,
            authorize: { true }, progress: { _ in }
          )
          switch result {
          case .success(let summary): NSLog("Bridge summary answer length: %d", summary.markdown.count)
          case .failure(let failure): NSLog("Bridge summary failure: %@", String(describing: failure))
          }
        }
      case "bridge-chat-run":
        if let bridgeModel = model.registeredLLMs.models.first(where: \.isBridge) {
          FeatureAIModelStore.shared.set(bridgeModel.id, for: .askAI)
          model.selectedTab = .askAI
          let configuration = model.askAIConfiguration
          NSLog("Feature AI askAI engine %@ model %@", String(describing: configuration.engine), configuration.llm.modelID)
          let result = await AIEngineService.answer(
            engine: configuration.engine, llm: configuration.llm,
            question: "Reply with exactly OK.", scopeLabel: "Bridge smoke test",
            context: "", history: ""
          )
          switch result {
          case .answer(let text): NSLog("Bridge smoke answer: %@", String(text.prefix(200)))
          case .failure(let failure): NSLog("Bridge smoke failure: %@", String(describing: failure))
          }
        }
      case "recording", "recording-discard":
        model.recordingTitle = "新しい録音"
        model.recordingElapsed = 1
        model.isRecording = true
        model.isCapturePresented = true
      case "recording-cycle":
        await runRecordingCycle()
      case "legal-terms":
        previewLegalDocument = .terms
      case "legal-privacy":
        previewLegalDocument = .privacy
      case "device-select":
        previewDeviceState = .idle
        previewDeviceFlow = true
      case "device-search":
        previewDeviceState = .scanning
        previewDeviceFlow = true
      case "device-connected":
        previewDeviceState = .connected("Omi")
        previewDeviceFlow = true
      case "device-help":
        previewDeviceState = .scanFinished
        previewDeviceFlow = true
      case "device-failed":
        previewDeviceState = .failed("電源を確認してから、接続し直してください。")
        previewDeviceFlow = true
      case "home-samples":
        _ = model.addScreenReviewSamples()
        model.selectedTab = .home
      case "home-samples-clear":
        model.deleteSampleContent()
        model.selectedTab = .home
      case "missing-meeting-fixture":
        model.selectedTab = .library
        model.libraryPath = [.meeting(UUID(uuidString: "A8E50000-0000-4000-8000-0000000FFFFF")!)]
      case "dialer-fixture":
        model.isDialerPresented = true
      case "device-details":
        let manager = OmiPairingManager(reviewState: .connected("Omi"))
        manager.applyReviewSnapshot(name: "Omi", firmware: "3.0.15", model: "Omi CV 1",
                                     manufacturer: "Based Hardware", battery: 82)
        previewDeviceDetailManager = manager
        previewDeviceDetailFlow = true
      default:
        break
      }
      #endif
      if BridgeStore.shared.isConnected {
        try? await BridgeStore.shared.enforceSharingPolicy(model: model)
      }
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active || phase == .background { model.recordSummaryLifecycle() }
      if phase == .active {
        model.scheduleWidgetSnapshot()
        Task { await model.processPendingWatchAudioImports() }
        Task { await model.resumeAfterProtectedDataAvailable() }
        Task { await WeeklyBackupService.exportIfDue(model: model) }
        model.resumePendingSummariesIfNeeded()
        Task { await PasteboardResumeNotice.postIfNeeded() }
        if BridgeStore.shared.isConnected {
          Task { try? await BridgeStore.shared.enforceSharingPolicy(model: model) }
        }
      }
      if phase == .background { model.scheduleBackgroundSummary() }
      appLock.handleScenePhase(phase, isRecording: model.isRecording)
    }
    .animation(reduceMotion ? nil : MemoraMotion.control, value: model.isImporting)
    .preferredColorScheme(appearance == .system ? nil : (appearance == .dark ? .dark : .light))
    .fullScreenCover(item: $previewLegalDocument) { document in
      NavigationStack {
        LegalDocumentView(document: document)
      }
    }
    #if DEBUG
    .sheet(isPresented: $previewBridge) {
      NavigationStack { BridgeSettingsView(isSheetRoot: true) }
    }
    .sheet(isPresented: $previewBridgeShare) {
      NavigationStack { BridgeSharingView(isSheetRoot: true) }
    }
    .sheet(isPresented: $previewCloudConsent) {
      CloudAIConsentView(request: CloudAIConsentRequest(
        entry: .askAI, company: .deepSeek, content: .languageModel)) { _ in
          previewCloudConsent = false
        }
        .tint(MemoraPalette.action)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
    .fullScreenCover(isPresented: $previewDeviceFlow) {
      OmiPairingView(
        manager: OmiPairingManager(reviewState: previewDeviceState),
        isReview: true
      )
    }
    .fullScreenCover(isPresented: $previewDeviceDetailFlow) {
      if let manager = previewDeviceDetailManager {
        NavigationStack {
          OmiDeviceDetailView(manager: manager)
        }
      }
    }
    #endif
    .alert("マイクへのアクセスが必要です", isPresented: $model.microphonePermissionDenied) {
      Button("設定を開く") {
        if let url = URL(string: UIApplication.openSettingsURLString) {
          openURL(url)
        }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("録音は許可した時だけ始まります。設定でマイクを許可すると、会話をこのiPhoneに保存できます。")
    }
    .alert("録音を開始できませんでした", isPresented: recordingErrorBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.recordingErrorMessage ?? "もう一度お試しください。")
    }
    .alert("録音を保存できませんでした", isPresented: $model.isUnsavedRecordingAlertPresented) {
      Button("もう一度試す") {
        Task { await model.retrySavingRecording() }
      }
      Button("あとで", role: .cancel) {}
    } message: {
      Text("録音と下書きは残っています。保存できるまで、新しい録音は始められません。「もう一度試す」を押してください。")
    }
    .alert("取り込めませんでした", isPresented: importErrorBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.importErrorMessage ?? "別の音声ファイルをお試しください。")
    }
    .alert("保存先が変更されました", isPresented: Binding(
      get: { model.projectFilingNotice != nil },
      set: { if !$0 { model.projectFilingNotice = nil } }
    )) {
      Button("閉じる", role: .cancel) { model.projectFilingNotice = nil }
    } message: {
      Text(model.projectFilingNotice ?? "")
    }
    .alert("音声を取り込みます", isPresented: pendingImportNoticeBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.pendingImportNotice ?? "")
    }
    .alert("取り込まれていない音声があります", isPresented: pendingInboxBinding) {
      Button("取り込む") { Task { await model.importInboxAudio() } }
      Button("削除", role: .destructive) { model.discardInboxAudio() }
      Button("あとで", role: .cancel) { model.pendingInboxCount = nil }
    } message: {
      Text("\(model.pendingInboxCount ?? 0)件の音声が、前回の取り込みの途中で残っています。")
    }
    .alert("保存データを読み込めませんでした", isPresented: loadFailureBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.loadFailureMessage ?? "")
    }
    .alert("ファイルを削除できませんでした", isPresented: deletionFailureBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.deletionFailureMessage ?? "")
    }
    .alert("保存できませんでした", isPresented: persistenceFailureBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.persistenceFailureMessage ?? "")
    }
    .alert("サンプルを削除しますか？", isPresented: $model.isSampleCleanupSuggested) {
      Button("削除", role: .destructive) {
        model.deleteSampleContent()
        model.completeSampleCleanupSuggestion()
      }
      Button("残す", role: .cancel) {
        model.completeSampleCleanupSuggestion()
      }
    } message: {
      Text("最初の記録を保存しました。表示用のサンプルが残っています。削除しますか？")
    }
    .sheet(item: $model.pendingCloudShare) { request in
      CloudShareSheet(share: request.share, container: request.container) {
        model.pendingCloudShare = nil
      }
    }
    .alert("チーム共有", isPresented: cloudShareMessageBinding) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.cloudShareMessage ?? "")
    }
    .alert("このiPhoneの記録へのリンク", isPresented: missingRecordBinding) {
      if model.missingRecordNotice?.offersTrash == true {
        Button("最近削除した項目を見る") {
          model.missingRecordNotice = nil
          model.isRecentlyDeletedPresented = true
        }
      }
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(model.missingRecordNotice?.message ?? "")
    }
    .sheet(isPresented: $model.isRecentlyDeletedPresented) {
      NavigationStack {
        RecentlyDeletedView(isSheetRoot: true)
          .navigationTitle("最近削除した項目")
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
              MinutesConfirmButton("完了") { model.isRecentlyDeletedPresented = false }
            }
          }
      }
    }
  }

  private var whatsNewEligible: Bool {
    !showsWhatsNew && !model.isRecording && !model.isImporting
      && !appLock.isLocked && !appLock.isCovered
      && !model.hasBlockingRootPresentation
      && model.pendingCloudShare == nil && previewLegalDocument == nil
      && model.pendingMailDraft == nil && model.pendingSourceCitation == nil
      && model.pendingAutoFilingOffer == nil && !model.isRecentlyDeletedPresented
      && !model.isRecorderConnectionPresented
      && model.missingRecordNotice == nil && model.persistenceFailureMessage == nil
  }

  private func presentWhatsNewIfReady() {
    guard model.isFreshInstall == false, whatsNewEligible,
          WhatsNewSheet.shouldPresent else { return }
    showsWhatsNew = true
  }

  private var missingRecordBinding: Binding<Bool> {
    Binding {
      model.missingRecordNotice != nil
    } set: { isPresented in
      if !isPresented {
        model.missingRecordNotice = nil
      }
    }
  }

  private var persistenceFailureBinding: Binding<Bool> {
    Binding {
      model.persistenceFailureMessage != nil
    } set: { isPresented in
      if !isPresented {
        model.persistenceFailureMessage = nil
      }
    }
  }

  private var cloudShareMessageBinding: Binding<Bool> {
    Binding {
      model.cloudShareMessage != nil
    } set: { isPresented in
      if !isPresented { model.cloudShareMessage = nil }
    }
  }

  private var loadFailureBinding: Binding<Bool> {
    Binding {
      model.loadFailureMessage != nil
    } set: { isPresented in
      if !isPresented {
        model.dismissLoadFailure()
      }
    }
  }

  private var deletionFailureBinding: Binding<Bool> {
    Binding {
      model.deletionFailureMessage != nil
    } set: { isPresented in
      if !isPresented {
        model.deletionFailureMessage = nil
      }
    }
  }

  #if DEBUG
  /// In-memory Ask AI fixture for checking the production background hook.
  /// Conversation persistence is suspended around the assignment, so the
  /// preview is never written to SQLite or treated as a real answer.
  private func previewAskAIMotion(streaming: Bool, long: Bool = false) {
    let question = "来週の打ち合わせに向けて、決まったことを整理して。"
    let partial = """
    来週の打ち合わせに向けて、記録から確認できた点を整理しました。

    - 公開範囲は社内に限定し、来週水曜までに田中さんが最終確認します。
    """
    let longTail = long ? "\n\n" + Array(repeating: "確認できた点を整理し、担当と期限を記録に残しています。", count: 28).joined(separator: "\n\n") : ""
    let previewDate = Date(timeIntervalSince1970: 1_792_353_600)
    var reply = AIChatMessage(role: .assistant, text: streaming ? partial + longTail : "", isThinking: true)
    reply.isAgentReply = true
    reply.traceQuery = question
    reply.createdAt = previewDate
    var user = AIChatMessage(role: .user, text: question)
    user.createdAt = previewDate
    let wasReady = model.conversationPersistenceReady
    model.conversationPersistenceReady = false
    model.aiMessages = [user, reply]
    model.conversationPersistenceReady = wasReady
    model.isAIChatResponding = true
    model.selectedTab = .askAI
  }

  /// Internal recording-sheet cycle for the motion check. It never writes a
  /// record; the levels are a display fixture, not microphone input.
  private func runRecordingCycle() async {
    model.recordingTitle = "新しい録音"
    model.recordingElapsed = 1
    model.isRecording = true
    model.isCapturePresented = true
    Task {
      for index in 0..<120 {
        model.levelMeter.update(from: 0.2 + 0.55 * abs(sin(Double(index) / 7)))
        try? await Task.sleep(for: .milliseconds(55))
      }
    }
    try? await Task.sleep(for: .seconds(3))
    model.isCapturePresented = false
    try? await Task.sleep(for: .seconds(1))
    model.isCapturePresented = true
    try? await Task.sleep(for: .seconds(3))
    model.isCapturePresented = false
  }
  #endif

  private var recordingErrorBinding: Binding<Bool> {
    Binding {
      model.recordingErrorMessage != nil
    } set: { isPresented in
      if !isPresented {
        model.recordingErrorMessage = nil
      }
    }
  }

  private var importErrorBinding: Binding<Bool> {
    Binding {
      model.importErrorMessage != nil
    } set: { isPresented in
      if !isPresented {
        model.importErrorMessage = nil
      }
    }
  }

  private var pendingImportNoticeBinding: Binding<Bool> {
    Binding {
      model.pendingImportNotice != nil
    } set: { isPresented in
      if !isPresented {
        model.pendingImportNotice = nil
      }
    }
  }

  @ViewBuilder
  private var lockOverlay: some View {
    if appLock.isLocked {
      LockScreenView(onUnlock: {
        Task { await appLock.unlock() }
      }, authenticationMessage: appLock.authenticationMessage, isAuthenticating: appLock.isAuthenticating)
      .transition(.opacity)
    } else if appLock.isCovered {
      // A plain cover for the app switcher, without the unlock button.
      MemoraPalette.background
        .ignoresSafeArea()
    }
  }

  private var pendingInboxBinding: Binding<Bool> {
    Binding {
      model.pendingInboxCount != nil
    } set: { isPresented in
      if !isPresented {
        model.pendingInboxCount = nil
      }
    }
  }
}
