import SwiftUI
import UIKit
import EventKit
import UniformTypeIdentifiers
import PhotosUI

struct RootTabView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var contrast
  #if DEBUG
  @AppStorage(NavigationEngine.defaultsKey) private var navigationEngine = NavigationEngine.defaultEngine
  #endif
  @State private var rootTabInteraction = RootTabInteraction()
  @State private var isComposing = false
  @State private var recordAIEdit: RecordAIEdit.Destination?
  @State private var settledComposerScope: AIQueryScope?
  @State private var composerScopeTask: Task<Void, Never>?
  @State private var isSidebarOpen = false
  @State private var pendingSidebarAction: (() -> Void)?
  @State private var isKeyboardVisible = false
  @State private var isCaptureMenuPresented = false
  @State private var isCaptureFileImporterPresented = false
  @State private var captureImportContext: LocalImportContext?
  @State private var captureMenuContext: LocalImportContext?
  @State private var pendingCaptureMenuAction: CaptureSheetAction?
  @State private var captureFileTypes: [UTType] = [.audio]
  @State private var isCapturePhotosPresented = false
  @State private var capturePhotos: [PhotosPickerItem] = []
  @State private var capturePhotoContext: LocalImportContext?
  @State private var isCameraPresented = false
  @State private var cameraContext: LocalImportContext?
  @State private var cameraPhoto: Data?
  @State private var isCaptureMediaImporting = false
  @State private var onlineMeetingContext: LocalImportContext?
  @State private var shouldStartOnlineMeeting = false
  @State private var isAskHistoryPresented = false
  @State private var intelligenceMotion = IntelligenceMotionController()
  @State private var rootTabScroll = RootTabScrollState()
  @State private var tabBarTravel: CGFloat = RootTabBar.layoutHeight
  @AppStorage(JournalPreferences.startedKey) private var journalStarted = false

  var body: some View {
    @Bindable var model = model

    SidebarContainer(isOpen: $isSidebarOpen, isEnabled: canRevealSidebar,
      onCloseAnimationCompleted: completeSidebarAction) {
      FileSidebarView(
        onSearch: { closeSidebar { model.sidebarSearchRequest = UUID() } },
        onHome: openHome,
        onLibrary: openWorkspaces,
        onJournal: openJournal,
        onAskAI: openAskAI,
        onTools: {
          selectFromSidebar { model.isToolsPresented = true }
        },
        onOpenTasks: openTasks,
        onOpenDocuments: openDocuments,
        onOpenPeople: openPeople,
        onOpenRecord: { id in
          selectFromSidebar {
            model.isToolsPresented = false
            model.openSavedMeeting(id)
          }
        },
        onOpenProjectChat: { id in
          selectFromSidebar {
            model.isToolsPresented = false
            model.openProjectChat(id)
          }
        },
        onOpenAskHistory: {
          closeSidebar {
            model.isToolsPresented = false
            model.selectedTab = .askAI
            isAskHistoryPresented = true
          }
        },
        onSettings: openSettings
      )
    } content: {
      GeometryReader { geometry in
        ZStack {
          // Keep navigation mounted, but move its UIKit-backed views outside
          // the viewport so they cannot cover or expose controls under Tools.
          tabSurface
            .offset(x: model.isToolsPresented ? -geometry.size.width : 0)
            .opacity(model.isToolsPresented ? 0 : 1)
            .allowsHitTesting(!model.isToolsPresented)
            .accessibilityHidden(model.isToolsPresented)
          if model.isToolsPresented {
            NavigationStack {
              ToolsView(onClose: { model.isToolsPresented = false })
            }
              .transition(.identity)
              .zIndex(1)
          }
        }
      }
    }
    .environment(\.revealMemoraSidebar, MemoraSidebarAction(id: ObjectIdentifier(model), action: openSidebar))
    #if DEBUG
    .task {
      if DebugUIPreview.isRequested("sidebar") {
        isSidebarOpen = true
      }
    }
    #endif
    .onChange(of: model.isToolsPresented) { _, isOpen in
      if isOpen {
        model.composerDismissRequests += 1
        dismissCaptureMenu()
      }
    }
    .onChange(of: model.isSearchActive) { _, isSearching in
      if isSearching {
        dismissCaptureMenu()
        rootTabScroll.reset()
      }
    }
    .onChange(of: isComposing) { _, composing in
      if composing { dismissCaptureMenu() }
    }
    .onChange(of: model.registeredLLMs.revision) { _, _ in
      model.interruptPendingSummaries(requiresUserRetry: true)
    }
    .onChange(of: model.selectedTab) { _, tab in
      rootTabScroll.reset()
      recordAIEdit = nil
      model.recordAIEditRequest = nil
      closeSidebar()
      // The composer belongs to the screen that was left; a new tab starts with
      // its content visible rather than behind a keyboard carried over.
      model.composerDismissRequests += 1
      // The capture popover belongs to the screen it opened on.
      model.isCaptureSourcePresented = false
      dismissCaptureMenu()
      // A search belongs to the tab it was opened on.
      model.isSearchActive = false
    }
    .onChange(of: model.activeNavigationPath) { _, _ in
      rootTabScroll.reset()
      recordAIEdit = nil
      model.recordAIEditRequest = nil
    }
    .onChange(of: model.recordAIEditRequest) { _, request in
      guard let request else { return }
      recordAIEdit = request
      model.recordAIEditRequest = nil
    }
    .onChange(of: composerScope, initial: true) { _, scope in
      recordAIEdit = nil
      settleComposerScope(scope)
    }
    // Without a tab row there is nothing to fold away. The question field would
    // travel the row's height and end up below the screen.
    .onChange(of: showsPrimaryTabs && !voiceOverEnabled, initial: true) { _, canCollapse in
      rootTabScroll.reset()
      rootTabScroll.setCollapseEnabled(canCollapse)
    }
    .onChange(of: rootTabScroll.isCollapsed) { _, collapsed in
      if collapsed { rootTabInteraction.cancel() }
    }
    .onChange(of: shouldShowComposer) { _, visible in if !visible { recordAIEdit = nil } }
    .onChange(of: scenePhase) { _, phase in
      model.updateRecordingResources(isForeground: phase == .active)
      // Automatic records written while the app was away land when it returns.
      if phase == .active {
        model.invalidateAICalendarContext()
        model.importAutoLifeLogInbox()
        Task { await model.refreshShareInbox() }
        model.scanInboxForAudio()
        // Automatic location logging ended with the Journal. Records already
        // written are still imported above; nothing new is collected.
      } else {
        // Leaving the foreground while the "always" prompt is requested is what
        // shows the prompt really appeared.
        AutoLocationLogger.shared.handleSceneInactive()
        if phase == .background {
          model.persistActiveAIConversation()
        }
      }
    }
    .onAppear {
      model.updateRecordingResources(isForeground: scenePhase == .active)
      #if DEBUG
      print("""
      Memora navigation: \(navigationEngine.rawValue) — \(navigationEngine.detail); \
      upstream 51fb191; build Debug; engine key \(NavigationEngine.defaultsKey)
      """)
      #endif
    }
    .task {
      Task.detached(priority: .utility) { MemoraLiveDrawing.preload() }
      await model.refreshShareInbox()
    }
    .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
      model.refreshRecordingResources()
    }
    .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
      model.refreshRecordingResources()
    }
    .task { await model.refreshTeams() }
    .onChange(of: model.spaces) { _, _ in Task { await model.refreshShareInbox() } }
    .onChange(of: model.currentTeamID) { _, _ in Task { await model.refreshShareInbox() } }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
      isKeyboardVisible = true
      rootTabScroll.reset()
    }
    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
      isKeyboardVisible = false
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
      model.invalidateAICalendarContext()
    }
    .fileImporter(isPresented: $isCaptureFileImporterPresented, allowedContentTypes: captureFileTypes) { result in
      let context = captureImportContext
      captureImportContext = nil
      switch result {
      case .success(let url):
        Task { await model.importInformationFile(url, context: context) }
      case .failure(let error):
        guard (error as NSError).code != NSUserCancelledError else { return }
        model.importErrorMessage = "ファイルを選択できませんでした。もう一度お試しください。"
      }
    }
    .sheet(isPresented: $isCaptureMenuPresented, onDismiss: completeCaptureMenuDismissal) {
      CaptureMenuSheet(onSelect: selectCaptureMenuItem)
    }
    .photosPicker(isPresented: $isCapturePhotosPresented, selection: $capturePhotos, maxSelectionCount: 6, matching: .images)
    .onChange(of: capturePhotos) { _, photos in
      guard !photos.isEmpty else { return }
      let context = capturePhotoContext
      capturePhotoContext = nil
      capturePhotos = []
      if let context {
        isCaptureMediaImporting = true
        Task {
          defer { isCaptureMediaImporting = false }
          await model.importCapturePhotos(photos, context: context)
        }
      }
    }
    .fullScreenCover(isPresented: $isCameraPresented, onDismiss: completeCameraDismissal) {
      CameraCaptureView { photo in
        guard cameraContext?.isCurrent(in: model) == true else {
          model.importErrorMessage = "保存先が変更されたため、撮影した資料を追加できませんでした。保存先を開き直して、もう一度お試しください。"
          isCameraPresented = false
          return
        }
        cameraPhoto = photo
        isCameraPresented = false
      }
    }
    .onChange(of: model.aiWorkspaceGeneration) { _, _ in
      recordAIEdit = nil
      isAskHistoryPresented = false
      dismissCaptureMenu()
      isCameraPresented = false
      cameraContext = nil
      cameraPhoto = nil
      isCapturePhotosPresented = false
      capturePhotoContext = nil
      capturePhotos = []
      isCaptureFileImporterPresented = false
      captureImportContext = nil
    }
    .sheet(isPresented: Binding(get: { model.isSourceAddPresented || model.sourceAddProjectID != nil }, set: { if !$0 { model.sourceAddProjectID = nil; model.isSourceAddPresented = false; model.sourceAddAsMemo = false } })) {
      ProjectSourceAddSheet(projectID: model.sourceAddProjectID, isMemo: model.sourceAddAsMemo)
    }
    .sheet(isPresented: $model.isFileCreationPresented) {
      FileCreationSheet()
    }
    .sheet(item: $model.pendingAutoFilingOffer) { offer in
      AutoFilingOfferSheet(offer: offer)
    }
    .sheet(isPresented: $model.isRecorderConnectionPresented) {
      OmiPairingView(manager: model.omiPairingManager)
    }
    .sheet(isPresented: $model.isCallSetupPresented) {
      CallSetupFlow()
    }
    .sheet(isPresented: $model.isDialerPresented) {
      DialerView()
    }
    .fullScreenCover(item: $model.activeCall) { session in
      ActiveCallView(session: session) {
        model.saveEndedCall(session)
      }
    }
    .sheet(isPresented: $model.isTeamCreationPresented) {
      TeamCreateSheet()
    }
    .sheet(isPresented: $model.isTeamJoinPresented) {
      TeamJoinSheet()
    }
    .sheet(item: $model.pendingMailDraft) { draft in
      MailDraftSheet(draft: draft) { model.pendingMailDraft = nil }
    }
    .sheet(item: $model.pendingSourceCitation) { target in
      ArtifactSourceDetailView(target: target, workspaceID: nil)
    }
    .sheet(isPresented: $model.isOnlineMeetingCapturePresented, onDismiss: completeOnlineMeetingDismissal) {
      NavigationStack {
        OnlineMeetingCaptureView {
          shouldStartOnlineMeeting = true
          model.isOnlineMeetingCapturePresented = false
        }
        .toolbar {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) {
              model.isOnlineMeetingCapturePresented = false
            }
          }
        }
      }
      .onAppear {
        shouldStartOnlineMeeting = false
        onlineMeetingContext = LocalImportContext(projectID: model.onlineMeetingCaptureSpaceID, in: model)
      }
    }
    .environment(\.memoraAuroraActive, isAuroraActive)
    .onAppear {
      UndoToastWindowController.shared.attach(model: model)
    }
    #if DEBUG
    .task(id: DebugUIPreview.requested) {
      guard let requested = DebugUIPreview.requested else { return }
      switch requested {
      case "askai-motion-thinking-frozen", "askai-motion-answering-frozen",
           "askai-motion-long-frozen":
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        intelligenceMotion.pause()
      case "askai-motion-finishing-frozen":
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        model.isAIChatResponding = false
        try? await Task.sleep(for: .milliseconds(360))
        guard !Task.isCancelled else { return }
        intelligenceMotion.pause()
      default:
        break
      }
    }
    #endif
  }

  private var isAuroraActive: Bool {
    FeatureFlags.isIntelligenceMotionEnabled && model.selectedTab == .askAI
      && intelligenceMotion.isEffectRunning
  }

  private func completeOnlineMeetingDismissal() {
    let event = model.onlineMeetingCaptureEvent
    let spaceID = model.onlineMeetingCaptureSpaceID
    let context = onlineMeetingContext
    let shouldStart = shouldStartOnlineMeeting
    model.onlineMeetingCaptureEvent = nil
    model.onlineMeetingCaptureSpaceID = nil
    onlineMeetingContext = nil
    shouldStartOnlineMeeting = false
    guard shouldStart else { return }
    guard let context else {
      model.recordingErrorMessage = "この保存先では録音できません。画面を開き直してください。"
      return
    }
    // Wait for the system's dismissal, rather than guessing its animation time.
    Task { await model.startCapture(event: event, spaceID: spaceID, context: context) }
  }

  private var usesReferenceNavigation: Bool {
    #if DEBUG
    navigationEngine == .reference
    #else
    false
    #endif
  }

  #if DEBUG
  private var referenceStyle: TabsBar.Style {
    var style = ReferenceTabsStyle.style(for: colorScheme, increasedContrast: contrast == .increased)
    if isAuroraActive { style.tint = colorScheme == .dark ? .white : UIColor(white: 0.1, alpha: 1) }
    return style
  }
  #endif

  private var tabSurface: some View {
    @Bindable var model = model
    return TabView(selection: $model.selectedTab) {
      rootTab(.home) { HomeView(onOpenSidebar: openSidebar).scrollDismissesKeyboard(.immediately) }
      rootTab(.library) { LibraryView(onOpenSidebar: openSidebar).scrollDismissesKeyboard(.immediately) }
      rootTab(.journal) { JournalRootView(onOpenSidebar: openSidebar).scrollDismissesKeyboard(.immediately) }
      rootTab(.askAI) {
        SearchView(isHistoryPresented: $isAskHistoryPresented, isComposing: isComposing,
          onOpenSidebar: openSidebar, intelligenceMotion: intelligenceMotion)
      }
    }
    .overlay(alignment: .bottom) { bottomFooter }
    .overlayPreferenceValue(RootTabBarAnchor.self) { anchor in
      if showsPrimaryTabs, !usesReferenceNavigation, let anchor {
        RootTabGlassOverlay(
          anchor: anchor,
          selection: model.selectedTab,
          interaction: rootTabInteraction
        )
        .modifier(RootTabCollapseChrome(state: rootTabScroll, role: .tabs))
      }
    }
    .accessibilityHidden(model.isCaptureSourcePresented)
    .background(MemoraPalette.background)
  }

  private func rootTab<Content: View>(_ tab: RootTab, @ViewBuilder content: () -> Content) -> some TabContent<RootTab> {
    Tab(value: tab) {
      content()
        .environment(\.rootTabScrollState, rootTabScroll)
        .toolbar(.hidden, for: .tabBar)
    } label: {
      Text(tab.title)
    }
  }

  private var bottomFooter: some View {
    @Bindable var model = model
    return ZStack(alignment: .bottom) {
      if showsPrimaryTabs {
        // The frost sits behind the footer's foreground, so it can rise above
        // the icon row without changing the measured scroll clearance.
        RootTabCollapsingFrost(state: rootTabScroll, travel: tabBarTravel,
          lettingColorThrough: isAuroraActive)
      } else if shouldShowComposer {
        // Detail screens have no tab row, and a keyboard lifts the composer
        // without a tab row either. The same frost keeps answer text from
        // showing below the floating question field while the glass stays as is.
        RootTabFrost()
          .frame(height: 96)
          .allowsHitTesting(false)
          .ignoresSafeArea(edges: isKeyboardVisible ? [] : .bottom)
          .accessibilityHidden(true)
      }
      VStack(spacing: 0) {
        bottomControls
        if showsPrimaryTabs {
          Group {
            if usesReferenceNavigation {
              #if DEBUG
              ReferenceTabBar(
                selection: $model.selectedTab,
                isInteractive: canInteractWithRootTabs,
                collapseState: rootTabScroll,
                onReselect: { tab in
                  if tab == .askAI, isAskHistoryPresented {
                    isAskHistoryPresented = false
                    return
                  }
                  model.reselectTab(tab)
                },
                style: referenceStyle
              )
              #endif
            } else {
              RootTabBar(
                selection: $model.selectedTab,
                interaction: rootTabInteraction,
                isInteractive: canInteractWithRootTabs,
                collapseState: rootTabScroll,
                onReselect: { tab in
                  if tab == .askAI, isAskHistoryPresented {
                    isAskHistoryPresented = false
                    return
                  }
                  model.reselectTab(tab)
                }
              )
            }
          }
          .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            guard height > 0, abs(height - tabBarTravel) > 0.5 else { return }
            tabBarTravel = height
          }
          .modifier(RootTabCollapseChrome(state: rootTabScroll, role: .tabs, travel: tabBarTravel))
        }
      }
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
        if abs(model.bottomControlsHeight - height) > 0.5 {
          model.bottomControlsHeight = height
        }
      }
    }
    .allowsHitTesting(shouldShowComposer || showsPlaybackBar || showsPrimaryTabs)
  }

  private var showsPrimaryTabs: Bool {
    RootNavigation.showsPrimaryTabs(in: model.activeNavigationPath)
      && !isSearchCovering && !isComposing && !isKeyboardVisible && !model.isInlineEditing
      && !isShowingMeetingDetail && !model.isToolsPresented
  }

  private var canInteractWithRootTabs: Bool {
    scenePhase == .active && !isSidebarOpen && !isAskHistoryPresented
      && !isCaptureMenuPresented && !isCaptureFileImporterPresented && !isCapturePhotosPresented && !isCameraPresented
      && !model.isCapturePresented && !model.isCaptureSourcePresented && !model.isOnlineMeetingCapturePresented
      && !model.isSourceAddPresented && model.sourceAddProjectID == nil && !model.isRecorderConnectionPresented
      && !model.isFileCreationPresented && !model.isAddTaskPresented
      && !model.isSettingsPresented && !model.isAuthPresented && !model.isPaywallPresented
      && !model.isTeamCreationPresented && !model.isTeamJoinPresented
      && !model.isCallSetupPresented && !model.isDialerPresented && model.activeCall == nil
      && model.pendingMailDraft == nil && model.pendingSourceCitation == nil
  }

  private var bottomControls: some View {
    // A small gap keeps the composer and the bar reading as one block.
    return VStack(spacing: 12) {
      // The recording's transport rides above the composer, on the same floating
      // layer, so it never overlaps the composer or the home indicator.
      if showsPlaybackBar, let player = model.activePlayback {
        MeetingPlaybackBar(player: player)
          .padding(.horizontal, MemoraSpacing.screen)
          .transition(
            reduceMotion
              ? .opacity
              : .move(edge: .bottom).combined(with: .opacity)
          )
      }

      // The composer owns the row; the capture FAB floats at its trailing
      // edge. The reserve stays fixed while collapsing so the text field keeps
      // its width and the background grows instead.
      ZStack(alignment: .trailing) {
        if shouldShowComposer {
          if let destination = recordAIEdit {
            RecordAIEditComposer(destination: destination) { recordAIEdit = nil }
              .frame(maxWidth: .infinity, alignment: .leading)
          } else {
            QuickAIComposer(
              scope: settledComposerScope ?? composerScope,
              isComposing: $isComposing,
              keepsFocusAfterSubmit: model.selectedTab == .askAI || model.activeProjectChatID != nil,
              compactIdle: true,
              collapseState: rootTabScroll,
              collapseBackgroundExtension: showsCaptureButtons
                ? CaptureFloatingButtons.controlSize + MemoraSpacing.sm : 0
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, showsCaptureButtons
              ? CaptureFloatingButtons.controlSize + MemoraSpacing.sm : 0)
            .modifier(RootTabCollapseChrome(state: rootTabScroll, role: .composer, travel: tabBarTravel))
            .transition(.opacity)
          }
        }

        // Keep the importer host mounted even while its visual plus is hidden;
        // the zero frame keeps the picker state without taking row width.
        CaptureFloatingButtons(spaceID: model.visibleProjectID, isVisible: showsCaptureButtons,
          collapseState: rootTabScroll,
          includesProjectCreation: model.selectedTab == .library && model.libraryPath.isEmpty,
          onOpenCaptureMenu: presentCaptureMenu)
          .frame(width: showsCaptureButtons ? CaptureFloatingButtons.controlSize : 0,
                 height: showsCaptureButtons ? CaptureFloatingButtons.controlSize : 0)
          .opacity(showsCaptureButtons ? 1 : 0)
          .modifier(RootTabCollapseChrome(state: rootTabScroll, role: .capture,
                                          isPresented: showsCaptureButtons, travel: tabBarTravel,
                                          extensionWidth: showsCaptureButtons
                                            ? CaptureFloatingButtons.controlSize + MemoraSpacing.sm : 0))
          .disabled(isCaptureMediaImporting)
      }
      .frame(maxWidth: .infinity, alignment: .trailing)
      .frame(maxWidth: MemoraSpacing.readingWidth)
      .padding(.horizontal, MemoraSpacing.screen)
      .frame(maxWidth: .infinity)

    }
    .padding(.top, shouldShowComposer || showsPlaybackBar ? MemoraSpacing.xs : 0)
    .padding(.bottom, shouldShowComposer || showsPlaybackBar ? footerBottomSpacing : 0)
    .animation(nil, value: isComposing)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: model.activePlayback != nil)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: model.isInlineEditing)
    .animation(reduceMotion ? nil : MemoraMotion.screen, value: shouldShowComposer)
    // Leaving or opening a record moves the bar with the screen, rather than
    // letting it snap in or out.
    .animation(reduceMotion ? nil : MemoraMotion.screen, value: isShowingMeetingDetail)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: model.isCaptureSourcePresented)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: isSearchCovering)
  }

  private var footerBottomSpacing: CGFloat {
    if showsPrimaryTabs { return MemoraSpacing.xs }
    return isKeyboardVisible ? MemoraSpacing.md : MemoraSpacing.sm
  }

  private var showsCaptureButtons: Bool {
    guard model.selectedTab != .askAI, shouldShowComposer, !isComposing, !isKeyboardVisible,
          !isShowingMeetingDetail, recordAIEdit == nil else { return false }
    let folderTab = model.activeFolderWorkspaceID == RootNavigation.projectID(in: model.activeNavigationPath)
      ? model.activeFolderWorkspaceTab : ProjectWorkspaceTab.overview
    return RootNavigation.offersCapture(tab: model.selectedTab, path: model.activeNavigationPath,
      folderTab: folderTab)
  }

  /// An open search, or picking files, takes the screen until a record is
  /// opened on top of it.
  private var isSearchCovering: Bool {
    RootNavigation.searchCoversScreen(tab: model.selectedTab, path: model.activeNavigationPath,
      isSearching: model.isSearchActive, isSelectingFiles: model.isFileSelectionActive)
  }

  /// The transport only appears while a detail is playing and no field (the
  /// composer or an inline editor) owns the keyboard.
  private var showsPlaybackBar: Bool {
    !isWholeRecordWaitingOrFailurePage
      && model.activePlayback != nil && !isComposing && !isKeyboardVisible && !model.isInlineEditing
  }

  private var canRevealSidebar: Bool {
    guard !model.isToolsPresented, !model.isCaptureSourcePresented, !isCaptureMenuPresented,
          !model.isSearchActive else { return false }
    switch model.selectedTab {
    case .home, .library, .journal:
      return model.activeNavigationPath.isEmpty
    case .askAI:
      return true
    }
  }

  private func presentCaptureMenu() {
    guard !isCaptureMenuPresented, !model.isImporting, !isCaptureMediaImporting,
          let context = LocalImportContext(projectID: model.visibleProjectID, in: model) else { return }
    InteractionFeedback.shared.send(.tap)
    pendingCaptureMenuAction = nil
    captureMenuContext = context
    isCaptureMenuPresented = true
  }

  private func dismissCaptureMenu() {
    pendingCaptureMenuAction = nil
    isCaptureMenuPresented = false
  }

  private func selectCaptureMenuItem(_ action: CaptureSheetAction) {
    guard isCaptureMenuPresented, pendingCaptureMenuAction == nil else { return }
    pendingCaptureMenuAction = action
    isCaptureMenuPresented = false
  }

  /// A picker or the recorder may present another sheet; wait for the system's
  /// dismissal callback rather than racing its transition with a fixed delay.
  private func completeCaptureMenuDismissal() {
    guard !isCaptureMenuPresented else { return }
    let action = pendingCaptureMenuAction
    let context = captureMenuContext
    pendingCaptureMenuAction = nil
    captureMenuContext = nil
    guard let action else { return }
    routeCaptureAction(action, context: context)
  }

  private func routeCaptureAction(_ action: CaptureSheetAction, context: LocalImportContext?) {
    guard let context, context.isCurrent(in: model) else {
      model.importErrorMessage = "保存先が変更されました。画面を開き直してください。"
      return
    }
    switch action {
    case .importAudio, .files:
      captureImportContext = context
      captureFileTypes = action == .importAudio ? [.audio] : [.data]
      isCaptureFileImporterPresented = true
    case .recording:
      Task { await model.startCapture(spaceID: context.projectID, context: context) }
    case .onlineMeeting:
      Task {
        guard context.isCurrent(in: model) else { return }
        await model.performCaptureMenuAction(.onlineMeeting, projectID: context.projectID)
      }
    case .newNote, .link:
      model.sourceAddProjectID = context.projectID
      model.sourceAddAsMemo = action == .newNote
      model.isSourceAddPresented = true
    case .photos:
      capturePhotoContext = context
      isCapturePhotosPresented = true
    case .camera:
      cameraContext = context
      cameraPhoto = nil
      isCameraPresented = true
    }
  }

  private func completeCameraDismissal() {
    let photo = cameraPhoto, context = cameraContext
    cameraPhoto = nil
    cameraContext = nil
    guard let photo, let context, context.isCurrent(in: model) else { return }
    isCaptureMediaImporting = true
    Task {
      defer { isCaptureMediaImporting = false }
      await model.importCameraPhoto(photo, context: context)
    }
  }

  private func openSidebar() {
    guard canRevealSidebar || model.isToolsPresented else { return }
    pendingSidebarAction = nil
    // Let a focused composer start yielding the keyboard before the drawer
    // moves, so its layout change does not fight the slide.
    model.composerDismissRequests += 1
    setSidebar(open: true)
  }

  private func closeSidebar() {
    guard isSidebarOpen else { return }
    setSidebar(open: false)
  }

  private func closeSidebar(completion: @escaping () -> Void) {
    guard isSidebarOpen else { completion(); return }
    // The tab surface contains unrelated animations. Wait only for the drawer's
    // own transform, not for every animation in a presentation transaction.
    pendingSidebarAction = completion
    setSidebar(open: false)
  }

  private func completeSidebarAction() {
    guard !isSidebarOpen, let action = pendingSidebarAction else { return }
    pendingSidebarAction = nil
    action()
  }

  private func selectFromSidebar(_ update: () -> Void) {
    // Do not let a pushed route or the composer's own animations compete with
    // the full-screen drawer closing over the newly selected destination.
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      model.composerDismissRequests += 1
      model.isSearchActive = false
      update()
    }
    closeSidebar()
  }

  private func setSidebar(open: Bool) {
    withAnimation(reduceMotion ? nil : MemoraMotion.drawer) {
      isSidebarOpen = open
    }
  }

  private func openDocuments() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .library
      model.libraryPath = [.documents]
    }
  }

  private func openHome() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .home
    }
  }

  private func openJournal() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .journal
    }
  }

  private func openAskAI() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .askAI
    }
  }

  private func openWorkspaces() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.openProjects()
    }
  }

  private func openPeople() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .library
      model.libraryPath = [.people]
    }
  }

  private func openTasks() {
    selectFromSidebar {
      model.isToolsPresented = false
      model.selectedTab = .library
      model.libraryPath = [.tasks]
    }
  }

  private func openSettings() {
    closeSidebar { model.openSettings() }
  }

  /// The composer on a note changes its prompt only after the zoom has
  /// finished expanding the row into the page.
  private func settleComposerScope(_ scope: AIQueryScope) {
    composerScopeTask?.cancel()
    let entersNote: Bool = {
      if case .file = scope { return true }
      return false
    }()
    guard entersNote, !reduceMotion else {
      settledComposerScope = scope
      return
    }
    composerScopeTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(420))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : MemoraMotion.control) {
        settledComposerScope = scope
      }
    }
  }

  private var composerScope: AIQueryScope {
    if let id = model.activeProjectChatID, let projectID = model.projectChat(id: id)?.projectID,
       model.space(id: projectID) != nil { return .space(projectID) }
    if case .projectSource(let id) = model.activeNavigationPath.last,
       let projectID = model.source(id: id)?.projectID, model.space(id: projectID) != nil { return .space(projectID) }
    if case .projectPDF(let id, _) = model.activeNavigationPath.last,
       let projectID = model.source(id: id)?.projectID, model.space(id: projectID) != nil { return .space(projectID) }
    if model.selectedTab == .journal, model.activeNavigationPath.isEmpty {
      return .journal(JournalQueryPeriod(mode: model.journalMode, date: model.journalSelectedDate))
    }
    return RootNavigation.scope(tab: model.selectedTab, path: model.activeNavigationPath,
      detailMeetingID: model.activeDetailMeetingID, detailTab: model.activeDetailTabs.last)
  }

  /// A record with nothing readable yet shows a whole-screen waiting or
  /// failure page. Only then do the question field and bottom glass step
  /// aside; an ordinary record with an inline wait keeps them.
  private var isWholeRecordWaitingOrFailurePage: Bool {
    let pathID: UUID? = if case .meeting(let id) = model.activeNavigationPath.last { id } else { nil }
    guard isShowingMeetingDetail, let id = pathID ?? model.activeDetailMeetingID,
          let meeting = model.meeting(id: id) else { return false }
    let working: Bool = {
      switch meeting.status {
      case .importing, .transcribing, .organizing: true
      default: false
      }
    }()
    let failed: Bool = {
      if case .failed = meeting.status { return true }
      return false
    }()
    guard working || failed else { return false }
    return meeting.transcript.isEmpty
      && meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && meeting.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      && meeting.photoFileNames?.isEmpty != false
      && meeting.recordingMarkers.isEmpty
  }

  private var shouldShowComposer: Bool {
    guard !model.isToolsPresented, !model.isInlineEditing, !isSearchCovering,
          !isWholeRecordWaitingOrFailurePage else { return false }
    // The archive is a storage view and does not offer an AI question.
    if case .journalArchive = model.activeNavigationPath.last { return false }
    // A question there would search every note, not only this meeting's.
    if case .noteThread = model.activeNavigationPath.last { return false }
    if model.selectedTab == .journal {
      switch model.activeNavigationPath.last {
      case .journalSettings, .journalRecap: return false
      default: break
      }
      if !journalStarted && model.meetings.isEmpty && model.lifeLogEntries.isEmpty && model.ownTasks.isEmpty {
        return false
      }
    }
    if case .projectChat(let id) = model.activeNavigationPath.last {
      guard let projectID = model.projectChat(id: id)?.projectID, model.space(id: projectID) != nil else { return false }
    }
    // Every list tab, including Ask AI, uses the shared input above the bar.
    return true
  }

  private var isShowingMeetingDetail: Bool {
    if case .file = composerScope { return true }
    return false
  }
}
