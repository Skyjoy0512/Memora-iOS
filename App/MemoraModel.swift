import ActivityKit
import Foundation
import Observation
import UIKit
import UniformTypeIdentifiers

@MainActor
@Observable
final class MemoraModel {
  @ObservationIgnored let localStore = LocalStore.shared
  var selectedTab = RootTab.home {
    didSet { didChangeTab(from: oldValue) }
  }
  @ObservationIgnored var conversationPersistenceReady = false
  @ObservationIgnored var conversationSaveTask: Task<Void, Never>?
  @ObservationIgnored var aiWorkspaceGeneration = UUID() {
    didSet { SummaryArtifactCache.shared.revoke(erasing: !isStoreProtected) }
  }
  /// Home, Library, Journal and Ask AI keep their own stacks, so a meeting or folder
  /// left open on one screen never catches a capture or a push meant for
  /// another.
  var homePath: [LibraryRoute] = []
  var libraryPath: [LibraryRoute] = []
  /// The next meeting that has an earlier note, set by Home from the calendar.
  var nextMeetingNote: NextMeetingNote?
  @ObservationIgnored var tomorrowFirstEvent: Date?
  var journalPath: [LibraryRoute] = []
  /// The tab selected inside the folder workspace currently on screen, so the
  /// root controls can hide capture on the folder's Chat sections.
  var activeFolderWorkspaceID: UUID?
  var activeFolderWorkspaceTab: ProjectWorkspaceTab = .overview
  var tabReselectRequest: RootTabReselectRequest?
  var journalMode: JournalMode = .day
  var journalSelectedDate = Calendar.current.startOfDay(for: .now)
  var recentProjectIDs: [UUID] = (UserDefaults.standard.stringArray(forKey: "memora.projects.recentIDs") ?? []).compactMap(UUID.init(uuidString:))
  var isFileCreationPresented = false
  /// Teams the person belongs to, as the cloud reports them.
  var teamWorkspaces: [TeamWorkspace] = []
  /// The open team, or nil for the personal workspace. A setting, so it is
  /// kept in UserDefaults and restored next launch.
  var currentTeamID: String? = UserDefaults.standard.string(forKey: StorageKey.currentTeamID) {
    didSet {
      UserDefaults.standard.set(currentTeamID, forKey: StorageKey.currentTeamID)
      if oldValue != currentTeamID {
        SummaryArtifactCache.shared.revoke(erasing: !isStoreProtected)
        invalidatePendingWebhookDeliveries()
        invalidatePendingCloudShare()
        MemoryRetrievalOrchestrator.invalidate()
        didChangeConversationWorkspace(from: oldValue)
        cancelProjectWebFetches()
        interruptPendingSummaries(requiresUserRetry: true)
        if oldValue != nil, currentTeamID == nil {
          Task { await processPendingWatchAudioImports() }
        }
      }
    }
  }
  var isTeamCreationPresented = false
  var isCallSetupPresented = false
  var isDialerPresented = false
  /// The call on screen, while one is connected.
  var activeCall: PhoneCallSession?
  /// The telephony behind calls. Swapped for the real provider once connected.
  @ObservationIgnored var callingService: any CallingService = UnconfiguredCallingService()
  var isTeamJoinPresented = false
  /// The cloud service behind teams. Swapped for the real one once connected.
  @ObservationIgnored var teamBackend: any TeamBackend = UnconfiguredTeamBackend()
  var isSettingsPresented = false
  var settingsPath: [SettingsRoute] = []
  /// The Plaud-style tools hub: skills, templates and connectors.
  var isToolsPresented = false
  /// Opened by the contextual create button on the tasks tab.
  var isAddTaskPresented = false
  /// A task to open for editing after its reminder was tapped.
  var pendingTaskEditID: UUID?
  /// Shown when a `memora://` link points at a record this device does not
  /// have. It says what the link is and how to get the record back.
  var missingRecordNotice: MissingRecordNotice?
  var isRecentlyDeletedPresented = false

  /// Records stay on the device unless Plus turns cloud storage on.
  var cloudStorageEnabled = false {
    didSet { UserDefaults.standard.set(cloudStorageEnabled, forKey: StorageKey.cloudStorage) }
  }
  /// Set only while a transient in-memory edit is applied, so the observable
  /// collection updates without running the stored-change side effects.
  @ObservationIgnored var isApplyingTransientMeetingUpdate = false
  @ObservationIgnored var transientMeetingUpdateIndex: Int?
  var meetings: [Meeting] {
    didSet {
      if isApplyingTransientMeetingUpdate {
        // A progress label changes nothing a sort, index or stored-change side
        // effect reads. Keep the cached row in an overlay until a screen asks
        // for the ordered rows; no full-array copy, re-sort or index rebuild
        // happens on the tick itself.
        let validIndex = transientMeetingUpdateIndex.flatMap { index in
          index < meetings.count && index < oldValue.count
            && meetings[index].id == oldValue[index].id ? index : nil
        }
        let keptOrder = meetingOrderCache.applyTransientUpdate(meetings: meetings, index: validIndex)
        if !keptOrder {
          // Only an order-breaking transient change (a changed createdAt)
          // invalidates readers that show the meeting list.
          collectionSearchRevision &+= 1
        }
        invalidatePendingWebhookDeliveries()
        invalidatePendingCloudShare()
        return
      }
      if let pendingIndex = pendingSingleMeetingUpdateIndex,
         let previous = pendingSingleMeetingPrevious,
         pendingIndex >= 0, pendingIndex < meetings.count, pendingIndex < oldValue.count,
         meetings.count == oldValue.count,
         meetings[pendingIndex].id == previous.id,
         oldValue[pendingIndex] == previous {
        pendingSingleMeetingUpdateIndex = nil
        pendingSingleMeetingPrevious = nil
        applySingleMeetingUpdate(previous: previous, updated: meetings[pendingIndex], at: pendingIndex)
        return
      }
      pendingSingleMeetingUpdateIndex = nil
      pendingSingleMeetingPrevious = nil
      folderSummaryCache = nil
      folderChatScopeCache.removeAll()
      invalidateSummaryArtifacts(previous: oldValue)
      MemoryRetrievalOrchestrator.invalidate()
      meetingIndex.invalidate()
      meetingOrderCache.invalidate()
      collectionSearchRevision &+= 1
      recordsPersistenceRevision &+= 1
      librarySearchSnapshot = nil
      homeSearchSnapshot = nil
      folderEntryIndexCache = nil
      folderEntryTreeCache.removeAll()
      // Only entries for records that are gone are dropped here; a record that
      // changed is invalidated at the update site, so one edit no longer throws
      // away every other record's cached search text.
      meetingSearchTexts = meetingSearchTexts.filter { id, _ in
        meetingIndex.element(id, in: meetings) != nil
      }
      rebuildMeetingAggregates()
      refreshSampleContentFlag()
      invalidatePendingWebhookDeliveries()
      invalidatePendingCloudShare()
    }
  }
  var spaces: [MemoraSpace] {
    didSet {
      spaceIndex.invalidate()
      folderSubtreeCache.removeAll()
      folderChildrenCache = nil
      folderDepthCache = nil
      folderSummaryCache = nil
      folderChatScopeCache.removeAll()
      collectionSearchRevision &+= 1
      homeSearchSnapshot = nil
      folderEntryIndexCache = nil
      folderEntryTreeCache.removeAll()
      refreshSampleContentFlag()
      invalidatePendingCloudShare()
    }
  }
  /// Documents and slides made from the records, newest first.
  var documents: [MemoraDocument] = [] {
    didSet {
      folderSummaryCache = nil
      folderChatScopeCache.removeAll()
      collectionSearchRevision &+= 1
      librarySearchSnapshot = nil
      folderEntryIndexCache = nil
      folderEntryTreeCache.removeAll()
    }
  }
  /// Knowledge derived from the records. Loaded after launch, never on the
  /// first frame; the originals stay in their own stores.
  var knowledgeItems: [KnowledgeItem] = []
  var knowledgeEvidence: [KnowledgeEvidence] = []
  var knowledgeEvents: [KnowledgeEvent] = []
  var knowledgeRelationships: [KnowledgeRelationship] = []
  var knowledgeJobs: [KnowledgeExtractionJob] = []
  var isKnowledgeLoaded = false
  @ObservationIgnored var knowledgeUnreadableRows = 0
  @ObservationIgnored var knowledgeTruncatedRows = 0
  /// A read that failed is not an empty layer. The screens say so instead of
  /// offering to build knowledge over rows that could not be read.
  var knowledgeLoadFailed = false
  /// The generation the in-memory rows were read or written at. A commit that
  /// does not match it is refused rather than overwriting newer rows.
  @ObservationIgnored var knowledgeGeneration = 0
  /// Bumped whenever the derived rows change, so a derived index can be rebuilt
  /// without observing every array.
  @ObservationIgnored var knowledgeContentRevision = 0
  @ObservationIgnored var knowledgeItemsBySource: [UUID: Set<UUID>] = [:]
  @ObservationIgnored var knowledgeIndexRevision = -1
  @ObservationIgnored let knowledgeWriteQueue = KnowledgeWriteQueue()
  @ObservationIgnored var knowledgeExtractionIsRunning = false
  @ObservationIgnored var pendingKnowledgeWork: [KnowledgeWork] = []
  /// Bounds the semantic pass per launch even when many records finish at once.
  @ObservationIgnored var knowledgeLevel2CallsThisLaunch = 0
  /// Calendar series that file their recordings into one folder. A rule is a
  /// reference to the folder; deleting the folder removes its rules.
  var autoFilingRules: [MeetingAutoFilingRule] = []
  /// The optional "next time too?" question, asked once after filing.
  var pendingAutoFilingOffer: AutoFilingOffer?
  /// What is known about the stored photos: sizes, their record, and the words
  /// read from them on this device. Rebuilt from the files, never the reverse.
  var mediaIndexEntries: [MediaIndexEntry] = [] {
    didSet {
      mediaSearchRevision &+= 1
    }
  }
  var projectSources: [ProjectSource] = [] {
    didSet {
      invalidateSummaryArtifacts(previous: oldValue)
      MemoryRetrievalOrchestrator.invalidate()
      projectSourceIndex.invalidate()
      folderSummaryCache = nil
      folderChatScopeCache.removeAll()
      collectionSearchRevision &+= 1
      librarySearchSnapshot = nil
      cachedSourceSearchFingerprint = nil
      folderEntryIndexCache = nil
      folderEntryTreeCache.removeAll()
    }
  }
  var projectChats: [ProjectChatThread] = []
  var webResearchReports: [WebResearchReport] = []
  var webResearchBusyIDs: Set<UUID> = []
  @ObservationIgnored var webResearchJobs: [UUID: Task<Void, Never>] = [:]
  var projectChatBusyIDs: Set<UUID> = []
  var projectSourceProcessingIDs: Set<UUID> = []
  @ObservationIgnored var sourcePreparationJobs: [UUID: (id: UUID, task: Task<Void, Never>)] = [:]
  @ObservationIgnored var projectWebFetchJobs: [UUID: (id: UUID, task: Task<WebSourceFetcher.Result, Error>)] = [:]
  var integrationUsage: [IntegrationUsage] = []
  @ObservationIgnored var mcpCredentialRevisions: [UUID: UUID] = [:]
  @ObservationIgnored var mcpPermissionRevision = UUID()
  @ObservationIgnored var mcpResultAuthorizations: [UUID: MCPResultAuthorization] = [:]
  @ObservationIgnored var gmailPermissionRevision = UUID()
  @ObservationIgnored var notionPermissionRevision = UUID()
  @ObservationIgnored var gmailResultAuthorizations: [UUID: GmailAgentReadContext] = [:]
  @ObservationIgnored var agentToolCallCounts: [UUID: Int] = [:]
  var shareInboxRequests: [ShareInboxRequest] = []
  var shareInboxRejectedIDs: [UUID] = []
  var shareInboxFailure: String?
  var isImportingShareInbox = false
  var projectChatStages: [UUID: String] = [:]
  @ObservationIgnored var widgetSnapshotJob: Task<Void, Never>?
  @ObservationIgnored var widgetSnapshotRequestID: UUID?
  var projectChatPartialAnswers: [UUID: String] = [:]
  @ObservationIgnored var projectChatJobs: [UUID: Task<Void, Never>] = [:]
  @ObservationIgnored var projectChatRequestIDs: [UUID: UUID] = [:]
  var sourceAddProjectID: UUID?
  var isSourceAddPresented = false
  var sourceAddAsMemo = false
  var voiceProfile: VoiceProfile?
  var speakerProfile: SpeakerProfile?
  var speakerProfileReference: SpeakerProfileReference?
  /// Other people's voices, each remembered with their consent.
  var knownVoices: [SpeakerProfile] = []
  var speakerNameHints: [SpeakerNameHint] = []
  var speakerAnalysisIDs: Set<UUID> = []
  var isEnrollingSpeaker = false
  @ObservationIgnored var speakerEnrollmentRevision = UUID()
  var speakerAnalysisMessages: [UUID: String] = [:]
  var tasks: [MemoraTask] {
    didSet {
      tasksRevision &+= 1
      MemoryRetrievalOrchestrator.invalidate()
      taskIndex.invalidate()
      tasksByMeeting = nil
      folderChatScopeCache.removeAll()
      refreshSampleContentFlag()
      invalidatePendingWebhookDeliveries()
      invalidatePendingCloudShare()
    }
  }
  var lifeLogEntries: [LifeLogEntry] {
    didSet {
      recordsPersistenceRevision &+= 1
      MemoryRetrievalOrchestrator.invalidate()
      newestEntries = nil
      rebuildLifeLogDays()
      refreshSampleContentFlag()
    }
  }
  /// Journal days newest first, with each day's records newest first. Built when
  /// the records change, so redraws reuse it.
  private(set) var lifeLogDays: [LifeLogDayGroup] = []
  /// Days that hold at least one record, for the calendar's dot.
  private(set) var markedLifeLogDays: Set<Date> = []
  private(set) var markedMeetingDays: Set<Date> = []
  /// Per-project counts and previews, and per-person record counts.
  private(set) var spaceAggregates: [UUID: SpaceAggregate] = [:]
  private(set) var personMeetingCounts: [UUID: Int] = [:]
  /// Records tagged with each person, newest first. The records are held by
  /// their position in `meetings`, not as copies, so a record that changes in
  /// place is always read in its current form.
  private(set) var meetingIndicesByPerson: [UUID: [Int]] = [:]
  /// Each record's title, for rows that only name their source record (a
  /// task's). Reading this instead of the record keeps those rows from
  /// redrawing whenever any record changes, such as a progress update.
  private(set) var meetingTitles: [UUID: String] = [:]
  var mailDrafts: [MailDraft] = []
  var companyTemplates: [CompanyTemplate] = []
  var aiPersonScopeID: UUID? {
    didSet { if oldValue != aiPersonScopeID { MemoryRetrievalOrchestrator.invalidate() } }
  }
  var aiConversationID = UUID()
  var aiHistory: [AIConversationEntry] {
    didSet { MemoryRetrievalOrchestrator.invalidate(kind: .episode) }
  }
  /// People who can be tagged on recordings.
  var people: [Person] = [] {
    didSet {
      MemoryRetrievalOrchestrator.invalidate()
      personIndex.invalidate()
      refreshSampleContentFlag()
    }
  }
  /// Positions for the array lookups the screens do constantly.
  @ObservationIgnored private var meetingIndex = IdentifiableIndex<Meeting>()
  @ObservationIgnored var taskIndex = IdentifiableIndex<MemoraTask>()
  @ObservationIgnored var projectSourceIndex = IdentifiableIndex<ProjectSource>()
  @ObservationIgnored var meetingSearchTexts: [UUID: String] = [:]
  /// Bumped only when a persisted record or journal change is published.
  /// Async saves compare this after an off-actor encoding to detect a later
  /// MainActor save and rebuild from the current snapshot instead of
  /// overwriting it. Transient progress writes deliberately do not bump it.
  @ObservationIgnored private(set) var recordsPersistenceRevision: UInt64 = 0
  /// Set only by `publishMeetingUpdate` around one stored single-record edit,
  /// so the collection observer can update derived indexes incrementally
  /// instead of sorting and rebuilding every aggregate for one changed row.
  @ObservationIgnored private var pendingSingleMeetingUpdateIndex: Int?
  @ObservationIgnored private var pendingSingleMeetingPrevious: Meeting?
  /// Startup maintenance runs once, after the first screen has appeared.
  @ObservationIgnored private var didRunDeferredStartupMaintenance = false
  @ObservationIgnored private var didFindUnreadableStartupData = false
  /// The records newest first, built when the collection changes rather than
  /// on every Home render. Dropped by `meetings`'s observer.
  @ObservationIgnored let meetingOrderCache = MeetingOrderCache()
  /// Search snapshots are built once per data change; the observable revision
  /// lets SwiftUI notice both the cached value and its invalidation.
  @ObservationIgnored var librarySearchSnapshot: [LibrarySearchCandidate]?
  @ObservationIgnored var homeSearchSnapshot: [HomeSearchCandidate]?
  @ObservationIgnored var cachedSourceSearchFingerprint: Int?
  @ObservationIgnored var folderEntryIndexCache: FolderEntryIndex?
  @ObservationIgnored var folderEntryTreeCache: [UUID: [LibraryEntryRef]] = [:]
  @ObservationIgnored var knowledgeEvidenceByIDCache: (revision: Int, values: [UUID: KnowledgeEvidence])?
  private(set) var collectionSearchRevision = 0
  private(set) var tasksRevision = 0
  /// Background time held for a record, by record. Never saved.
  @ObservationIgnored var processingLeases: [UUID: UUID] = [:]
  /// Only while a transcription runs; never saved.
  var transcriptionProgress: [UUID: TranscriptionProgress] = [:]
  private(set) var mediaSearchRevision = 0
  /// Each folder's subtree, dropped whenever a folder moves or is removed.
  @ObservationIgnored var folderSubtreeCache: [UUID: Set<UUID>] = [:]
  /// Sibling lists and depths, dropped with the same folder-collection change.
  @ObservationIgnored var folderChildrenCache: [UUID?: [MemoraSpace]]?
  @ObservationIgnored var folderDepthCache: [UUID: Int]?
  /// Folder counts and latest activity, built once per data change rather than
  /// rescanning every record for every card and body pass.
  @ObservationIgnored var folderSummaryCache: FolderSummaryIndex?
  /// Each folder's cached overview, keyed by the revisions that can change it.
  @ObservationIgnored var folderOverviewCache: [UUID: FolderOverview.CacheEntry] = [:]
  /// Deduplicated chat-suggestion counts per folder, cleared with record or
  /// folder data changes. The cache key also separates workspace and engine mode.
  @ObservationIgnored var folderChatScopeCache: [FolderChatScopeCacheKey: FolderChatScopeCounts] = [:]
  /// The tool registry is rebuilt from the same inputs over and over during one
  /// agent turn, so the last one is kept until those inputs change.
  @ObservationIgnored var cachedToolRegistryInputs: ToolRegistryInputs?
  @ObservationIgnored var cachedToolRegistry: AIToolRegistry?
  /// The templates a person can pick from, kept until their own templates change.
  @ObservationIgnored var cachedSummaryChoices: [SummaryTemplateChoice]?
  @ObservationIgnored var cachedSummaryChoicesTemplates: [SummaryMarketTemplate]?
  @ObservationIgnored private var dayChangeObservers: [NSObjectProtocol] = []
  @ObservationIgnored private var inboxObserver: NSObjectProtocol?
  @ObservationIgnored private var localSaveFailureObserver: NSObjectProtocol?
  @ObservationIgnored private var taskReminderObserver: NSObjectProtocol?
  /// Audio files handed to the app while a recording owns the microphone.
  @ObservationIgnored var pendingImportURLs: [URL] = []
  @ObservationIgnored var pendingInformationImportContexts: [URL: LocalImportContext] = [:]
  /// Files being imported right now, so the Inbox scan never mistakes a file
  /// that is on its way in for one left behind.
  @ObservationIgnored var inFlightImportURLs: Set<URL> = []
  @ObservationIgnored private var spaceIndex = IdentifiableIndex<MemoraSpace>()
  @ObservationIgnored var personIndex = IdentifiableIndex<Person>()
  /// Tasks grouped by the meeting they belong to, built once per change.
  @ObservationIgnored private var tasksByMeeting: [UUID: [MemoraTask]]?
  /// The journal's records newest first, sorted once per change.
  @ObservationIgnored private var newestEntries: [LifeLogEntry]?
  /// Marketplace summary templates the person has added.
  var installedTemplateIDs: [String] = []
  /// Where finished summaries are sent. Settings; their URLs are in the keychain.
  var webhookEndpoints: [WebhookEndpoint] = MemoraModel.storedSetting([WebhookEndpoint].self, forKey: StorageKey.webhooks) ?? [] {
    didSet {
      MemoraModel.storeSetting(webhookEndpoints, forKey: StorageKey.webhooks)
      invalidatePendingWebhookDeliveries()
    }
  }
  /// How the last send to each endpoint went, for this session.
  var webhookResults: [UUID: WebhookResult] = [:]
  @ObservationIgnored var webhookDeliveries: [UUID: WebhookDeliveryJob] = [:]
  @ObservationIgnored var latestWebhookDeliveryIDs: [UUID: UUID] = [:]
  /// Remote MCP servers whose tools the agent may use. Settings; tokens are in
  /// the keychain.
  var customSkills: [MemoraSkill] = []
  var skillLastSelectedAt: [String: Date] = [:]
  var disabledSkillIDs: [String] = MemoraModel.storedSetting([String].self, forKey: "memora.skills.disabled") ?? [] {
    didSet { MemoraModel.storeSetting(disabledSkillIDs, forKey: "memora.skills.disabled") }
  }
  var disabledIntegrationIDs: [String] = MemoraModel.storedSetting([String].self, forKey: "memora.integrations.disabled") ?? [] {
    didSet {
      MemoraModel.storeSetting(disabledIntegrationIDs, forKey: "memora.integrations.disabled")
    }
  }
  var mcpServers: [MCPServerConfig] = MemoraModel.storedSetting([MCPServerConfig].self, forKey: StorageKey.mcpServers) ?? [] {
    didSet { MemoraModel.storeSetting(mcpServers, forKey: StorageKey.mcpServers) }
  }
  /// Web topics the person chose to watch. Searched only on an explicit tap.
  var researchWatches: [ResearchWatch] = MemoraModel.storedSetting(
    [ResearchWatch].self, forKey: StorageKey.researchWatches) ?? [] {
    didSet { MemoraModel.storeSetting(researchWatches, forKey: StorageKey.researchWatches) }
  }
  /// Bumped when a project suggestion is dismissed, so screens re-read it.
  var dismissedSuggestionRevision = 0
  /// The MCP tools offered to the running agent, by the name the model uses.
  @ObservationIgnored var activeMCPTools: [String: MCPTool] = [:]
  /// Templates the person wrote. User content, so kept in the record store.
  var customTemplates: [SummaryMarketTemplate] = []
  var occupationProfile: UserOccupationProfile = MemoraModel.storedSetting(UserOccupationProfile.self, forKey: "memora.occupationProfile") ?? UserOccupationProfile() {
    didSet { MemoraModel.storeSetting(occupationProfile, forKey: "memora.occupationProfile") }
  }
  var summaryPreferences: SummaryPreferences = SummaryPreferences.loadOrMigrate() {
    didSet { MemoraModel.storeSetting(summaryPreferences, forKey: "memora.summaryPreferences") }
  }
  /// What the person has taught the app about each kind of input.
  var summaryModePreference: SummaryModePreference = MemoraModel.storedSetting(SummaryModePreference.self, forKey: "memora.summaryModePreference") ?? SummaryModePreference() {
    didSet { MemoraModel.storeSetting(summaryModePreference, forKey: "memora.summaryModePreference") }
  }
  var automaticallyAnalyzesSpeakers = UserDefaults.standard.bool(forKey: "memora.automaticallyAnalyzesSpeakers") {
    didSet { UserDefaults.standard.set(automaticallyAnalyzesSpeakers, forKey: "memora.automaticallyAnalyzesSpeakers") }
  }
  /// The template automatic summaries use; nil is the built-in 詳細な概要.
  /// A setting, so it lives in UserDefaults.
  var defaultTemplateID: String? = UserDefaults.standard.string(forKey: StorageKey.defaultTemplate) {
    didSet { UserDefaults.standard.set(defaultTemplateID, forKey: StorageKey.defaultTemplate) }
  }
  /// Records that were deleted and can still be brought back.
  var trashedRecords: [TrashedRecord] = []
  /// Journal entries that were deleted and can still be brought back.
  var trashedLifeLogEntries: [TrashedLifeLogEntry] = []
  /// The Ask AI chat transcript.
  var aiMessages: [AIChatMessage] = [] {
    didSet { scheduleConversationSave() }
  }
  /// Company, product and people's names the person wants written correctly.
  /// A setting for the engines, so it is kept in UserDefaults.
  var glossaryTerms: [String] = UserDefaults.standard.stringArray(forKey: StorageKey.glossary) ?? [] {
    didSet { UserDefaults.standard.set(glossaryTerms, forKey: StorageKey.glossary) }
  }
  /// What Ask AI remembers about the person, newest first.
  var aiMemories: [AIMemory] = [] {
    didSet { MemoryRetrievalOrchestrator.invalidate() }
  }
  /// Whether questions carry the memories and relevant past conversations.
  /// A setting, so it lives in UserDefaults.
  var isAIMemoryEnabled = UserDefaults.standard.object(forKey: StorageKey.aiMemoryEnabled) as? Bool ?? true {
    didSet {
      if !isAIMemoryEnabled { MemoryRetrievalOrchestrator.invalidate() }
      UserDefaults.standard.set(isAIMemoryEnabled, forKey: StorageKey.aiMemoryEnabled)
    }
  }
  /// Ask AI works as an agent: it uses tools to read records and, with the
  /// person's approval, make documents, tasks, projects and memos.

  /// The change the agent is waiting for the person to approve or decline.
  var pendingAgentApproval: AgentApproval?
  /// Questions the agent asked and is waiting on.
  var pendingAgentQuestions: AgentQuestionRequest?
  /// An email the agent drafted, waiting to open in the composer.
  var pendingMailDraft: MailDraft?
  var pendingSourceCitation: ArtifactSourceTarget?
  var isAIChatResponding = false {
    didSet {
      if !isAIChatResponding { flushPendingResearchAnnouncements() }
    }
  }
  /// Research completions found while an answer was still being written.
  @ObservationIgnored var pendingResearchAnnouncementIDs: [UUID] = []
  var isCapturePresented = false
  var isCaptureSourcePresented = false
  var isRecorderConnectionPresented = false
  var sidebarSearchRequest: UUID?
  /// True while a tab's search is open. The tab bar and Ask AI step aside so
  /// the search reads as its own screen.
  var isSearchActive = false
  /// True while files are being picked on the Files tab. The tab bar and Ask
  /// AI step aside so the share, move and delete bar has the bottom edge.
  var isFileSelectionActive = false
  var isOnlineMeetingCapturePresented = false
  /// The calendar event a web meeting recording was started from, so the
  /// record takes its title and link like an in-person one.
  var onlineMeetingCaptureEvent: UpcomingMeeting?
  var isRecording = false
  var isRecordingPaused = false
  /// True only when an audio interruption paused a recording that was running.
  /// A manually paused recording stays manual across call interruption/end.
  @ObservationIgnored var recordingPausedByInterruption = false
  /// True while the running recording has gone quiet for a while. It only
  /// describes the recording that is running now; it is not a setting.
  var isRecordingQuiet = false
  /// True while permission is being asked for and the recorder is starting, so
  /// repeated taps cannot begin two recordings.
  var isPreparingCapture = false
  /// The calendar event the recording in progress was started from. Cleared
  /// as soon as the record is saved or discarded, so only that record keeps
  /// the link and no later recording is attached to the wrong event.
  var captureEvent: UpcomingMeeting?
  /// The recurring series behind `captureEvent`, read from the calendar while
  /// the destination is resolved. Stored on the record so a later occurrence
  /// finds its earlier meetings without depending on the occurrence identifier.
  var captureSeriesID: String?
  var recordingSpaceID: UUID?
  var projectFilingNotice: String?
  var onlineMeetingCaptureSpaceID: UUID?
  /// True while a recording is being finished and stored.
  var isSavingCapture = false
  /// True when a finished recording could not be stored. Its audio, its record
  /// and its draft are kept, and no new recording may start until it is saved
  /// or discarded, so one recording cannot replace another.
  var hasUnsavedRecording = false
  /// True while a stopped recording waits for unlock so its complete-protected
  /// database can be written. The audio and recovery draft stay safe and saving
  /// resumes automatically without an error alert.
  var isAwaitingUnlockToSaveRecording = false
  /// Written-so-far summary text per record while a single-request summary is
  /// streaming. Never persisted, shared or used by tasks.
  var liveSummaryPreviews: [UUID: String] = [:]
  /// One-screen pre-creation confirmation for slides.
  /// Transcription jobs deferred because protected files/keys were unreachable.
  @ObservationIgnored var lockedDeferredTranscriptionIDs: Set<UUID> = []
  @ObservationIgnored var lockedDeferredTranscriptionOptions: [UUID: Bool] = [:]
  /// Drives the retry alert. Separate from `hasUnsavedRecording` so dismissing
  /// the alert does not lift the block on starting a new recording.
  var isUnsavedRecordingAlertPresented = false
  /// True while a backup restore is preparing files and before its records are
  /// written, so a record added meanwhile cannot be silently replaced.
  var isRestoring = false {
    didSet {
      invalidatePendingWebhookDeliveries()
      invalidatePendingCloudShare()
      if isRestoring {
        SummaryArtifactCache.shared.revoke(erasing: !isStoreProtected)
        cancelProjectWebFetches()
        interruptPendingSummaries(requiresUserRetry: true)
      }
      else {
        recoverInterruptedProjectSources(includingPending: true)
        Task { await processPendingWatchAudioImports() }
      }
    }
  }
  var recordingElapsed: TimeInterval = 0
  /// Smoothed 0...1 loudness for the recording glow.
  /// The glow's microphone level, kept in its own observable object so the ~22
  /// updates a second redraw only the view drawing the glow.
  @ObservationIgnored let levelMeter = RecordingLevelMeter()
  var recordingPowerMode = RecordingPowerMode.current {
    didSet {
      UserDefaults.standard.set(recordingPowerMode.rawValue, forKey: RecordingPowerMode.settingsKey)
      refreshRecordingResources()
    }
  }
  var recordingConservesResources = false
  @ObservationIgnored var recordingIsForeground = true
  /// The live transcription shown while recording, on iOS 26 only. Display-only.
  @ObservationIgnored let realtimeTranscriber = RealtimeTranscriptionService()
  var recordingTitle = ""
  var recordingNote = ""
  var recordingMarkers: [RecordingMarker] = []
  var recordingErrorMessage: String?
  /// Explains why a recording paused itself (a call, a lost input), so the
  /// screen matches what actually happened.
  var recordingInterruptionMessage: String?
  var microphonePermissionDenied = false
  var isImporting = false
  var isImportingInboxAudio = false
  /// Last time a recording arrived from the paired Apple Watch.
  var watchLastReceivedAt: Date?
  /// Recordings from the Watch waiting in the dedicated inbox.
  var watchPendingImportCount = 0
  var watchCompanionAvailability: WatchCompanionAvailability = .checking
  @ObservationIgnored var watchAudioImportCoordinator: WatchAudioImportCoordinator?
  @ObservationIgnored var watchConnectivity: PhoneWatchConnectivity?
  @ObservationIgnored var isWatchImportLocked = false
  var watchPendingImportReason: WatchPendingImportReason {
    guard watchPendingImportCount > 0 else { return .none }
    if isRecording || isSavingCapture { return .recordingInProgress }
    if isWatchImportLocked || isRestoring || currentTeamID != nil || isImporting { return .waiting }
    return watchAudioImportCoordinator?.pendingReason() ?? .waiting
  }
  /// Shown as indeterminate while the copy cannot be measured.
  var importProgress: Double?
  /// The height of the floating controls within the tab's safe area.
  var bottomControlsHeight: CGFloat = 0
  /// Room a scroll view needs so its last item clears the floating controls.
  var bottomContentClearance: CGFloat {
    bottomControlsHeight + MemoraSpacing.lg
  }
  var importErrorMessage: String?
  /// Why the last import was refused, for an editor that asked to show the
  /// failure itself instead of through the global alert. The editor keeps its
  /// draft while it shows this.
  var localImportFailureMessage: String?
  /// Shown when an audio file was handed to the app while recording, to say it
  /// will be imported once the recording ends.
  var pendingImportNotice: String?
  /// Count of audio files left in the Inbox (an import that was cut short), so
  /// the person can import or remove them.
  var pendingInboxCount: Int?
  /// True when a first real recording or import landed while samples are still
  /// present, so the app offers once to remove them.
  var isSampleCleanupSuggested = false
  /// Whether the display samples are still among the records. Stored rather
  /// than computed so a screen showing the samples notice only redraws when the
  /// answer changes, not whenever any of the five lists does.
  private(set) var hasSampleContent = false
  /// Set when stored data exists but could not be read. The data is kept aside
  /// rather than overwritten with samples.
  var loadFailureMessage: String?
  /// The deletion that can still be taken back, shown as a toast. A newer one
  /// finalizes the one before it, so only one offer is ever live.
  var pendingUndo: UndoAction?
  /// Set when a media file that should have been removed could not be.
  var deletionFailureMessage: String?
  /// Set when a change could not be written to the local store.
  var persistenceFailureMessage: String?
  @ObservationIgnored var persistenceFailurePresentation = PersistenceFailurePresentation()
  var account: MemoraAccount? {
    didSet { if oldValue != account { aiWorkspaceGeneration = UUID() } }
  }
  /// The message of the last failed ChatGPT sign-in, when there is one.
  var chatGPTSignInFailureMessage: String?
  /// Whether a ChatGPT sign-in is running.
  var isChatGPTSigningIn = false
  var isAuthPresented = false
  var isPaywallPresented = false
  var omiPairingManager = OmiPairingManager()
  /// The details currently on screen, oldest first. A stack, not one value, so a
  /// screen opened over another cannot clear the one below it when it closes.
  /// Each screen owns one entry: SwiftUI can report the same screen appearing
  /// twice (a cancelled swipe back, a zoom), and that must not leave one behind.
  private var activeDetails: [(screen: UUID, meetingID: UUID, tab: RootTab)] = []
  var activeDetailMeetingIDs: [UUID] { activeDetails.map(\.meetingID) }
  var activeDetailTabs: [RootTab] { activeDetails.map(\.tab) }
  var activeDetailMeetingID: UUID? { activeDetailMeetingIDs.last }
  /// Asked by a source line to bring the open detail to its transcript at a
  /// time, instead of stacking a second copy of the same record.
  var detailPlaybackRequest: DetailPlaybackRequest?
  var recordAIEditDestination: RecordAIEdit.Destination?
  /// A transient request from the record detail to open the AI instruction
  /// composer. RootTabView consumes it and clears it.
  var recordAIEditRequest: RecordAIEdit.Destination?
  /// The playback running for the detail on screen, so its transport can live in
  /// the floating controls above the composer instead of over them.
  var activePlayback: AudioPlayerService?

  func pushActiveDetail(_ id: UUID, screen: UUID) {
    guard !activeDetails.contains(where: { $0.screen == screen }) else { return }
    activeDetails.append((screen: screen, meetingID: id, tab: selectedTab))
  }

  /// Removes this screen's own entry, leaving any screen opened above it alone.
  func popActiveDetail(screen: UUID) {
    guard activeDetails.contains(where: { $0.screen == screen }) else { return }
    activeDetails.removeAll { $0.screen == screen }
  }

  func isActiveDetail(_ id: UUID) -> Bool {
    activeDetailMeetingIDs.contains(id)
  }
  var composerFocusRequest: UUID?
  /// Lets a suggestion card use the composer’s real send, consent and refusal path.
  var composerSubmitRequest: UUID?
  var systemTaskFilterToday: Bool?
  /// Bumped by a screen to ask the focused composer to put the keyboard away.
  var composerDismissRequests = 0
  /// How many inline editors are open. The Ask AI field steps aside while the
  /// keyboard belongs to the document being edited.
  var inlineEditingCount = 0
  var isInlineEditing: Bool { inlineEditingCount > 0 }
  /// The inline editor that most recently took focus, so its screen can lift it
  /// clear of the keyboard.
  var focusedInlineEditorID: UUID?
  /// What is typed in the composer. It lives here, not in the view, so it
  /// survives the composer being rebuilt, and in the draft store so it survives
  /// the app being stopped.
  var composerDraftFailure: ComposerDraftStore.Failure?
  var composerDraft = "" {
    didSet {
      guard composerDraft != oldValue, composerDraftFailure == nil else { return }
      updateComposerMentions(from: oldValue, to: composerDraft)
      scheduleComposerDraftSave()
    }
  }
  var composerMentionCursorRequest: ComposerCursorRequest?
  var composerAttachment: AIAttachment? {
    didSet { saveComposerAttachment() }
  }
  var aiRequestRefusalMessage: String?
  @ObservationIgnored var agentPluginPolicies: [UUID: AIPluginExecutionPolicy] = [:]
  @ObservationIgnored var agentPresentationEvidence: [UUID: PresentationEvidencePack] = [:]
  @ObservationIgnored var approvedAgentTaskDrafts: [UUID: [AgentTaskDraft]] = [:]
  @ObservationIgnored var agentBlockedExternalTools: [UUID: Set<String>] = [:]
  var composerMentions: [ComposerMention] = [] {
    didSet { if composerMentions != oldValue { saveComposerMentions() } }
  }
  @ObservationIgnored private var composerDraftSaveTask: Task<Void, Never>?
  /// Auto-dismiss for the undo toast. Cancelled when the offer is taken or
  /// replaced, so only the live toast finalizes.
  @ObservationIgnored var undoDismissTask: Task<Void, Never>?
  private static let composerDraftKey = ComposerDraftStore.questionKey
  /// True when the store could not be read at startup. Persisting is refused
  /// while it is set, so unreadable existing data is never written over.
  @ObservationIgnored var isStoreProtected = false {
    didSet {
      if oldValue != isStoreProtected {
        SummaryArtifactCache.shared.revoke(erasing: !isStoreProtected)
      }
      invalidatePendingWebhookDeliveries()
      invalidatePendingCloudShare()
    }
  }
  /// The engine Ask AI and summaries actually use. The model owns it, so what
  /// the composer shows and what the request calls cannot drift apart.
  var registeredLLMs = RegisteredLLMStore()
  @ObservationIgnored var summaryConfigurationRevision = UUID()
  var aiEngine: AIEngine = .automatic {
    didSet {
      UserDefaults.standard.set(aiEngine.rawValue, forKey: StorageKey.aiEngine)
      if aiEngine != oldValue { summaryConfigurationRevision = UUID(); interruptPendingSummaries(requiresUserRetry: true) }
    }
  }
  /// The bring-your-own-key provider used when the engine is cloud.
  var aiProvider: LLMProvider = .defaultCloudProvider {
    didSet {
      UserDefaults.standard.set(aiProvider.rawValue, forKey: StorageKey.aiProvider)
      guard aiProvider != oldValue else { return }
      summaryConfigurationRevision = UUID()
      interruptPendingSummaries(requiresUserRetry: true)
      // Each provider remembers its own model, so switching back restores it.
      aiModelID = Self.storedModelID(for: aiProvider)
    }
  }
  /// The model called at the chosen provider.
  var aiModelID: String = "" {
    didSet {
      UserDefaults.standard.set(aiModelID, forKey: StorageKey.aiModel(aiProvider))
      if aiModelID != oldValue { summaryConfigurationRevision = UUID(); interruptPendingSummaries(requiresUserRetry: true) }
    }
  }
  /// The provider and model a cloud request goes to, read together.
  var aiSelection: LLMSelection {
    LLMSelection(provider: aiProvider, modelID: aiModelID)
  }

  static func storedModelID(for provider: LLMProvider) -> String {
    let stored = UserDefaults.standard.string(forKey: StorageKey.aiModel(provider)) ?? ""
    return stored.isEmpty ? provider.defaultModelID : stored
  }
  /// The request currently being answered, so a newer one can drop it.
  @ObservationIgnored var aiChatRequestID: UUID?
  var calendarContextRevision = UUID()
  @ObservationIgnored var aiChatTask: Task<Void, Never>?
  @ObservationIgnored var agentApprovalWaiter = AgentInteractionWaiter<Bool>()
  @ObservationIgnored var agentQuestionsWaiter = AgentInteractionWaiter<[String]>()

  /// Onboarding runs once. Sign-in and Plus stay optional so people can judge
  /// the app before committing to either.
  var hasCompletedOnboarding: Bool
  /// True only on the launch that had never stored the onboarding marker.
  let isFreshInstall: Bool
  var isSubscribed: Bool
  /// The chosen plan. Billing is not connected yet, so this is a local choice
  /// that decides which features are unlocked; nil means the free plan.
  var plan: MemoraPlan? { didSet { invalidatePendingCloudShare() } }
  /// A company license activated with a code; it outranks the personal plan.
  var license: MemoraLicense? { didSet { invalidatePendingCloudShare() } }
  /// Team features come with the team plan or a company license.
  var hasTeamPlan: Bool { activeLicense != nil || plan?.includesTeam == true }
  var hasOfferedPlus: Bool

  @ObservationIgnored var recordingURL: URL?
  @ObservationIgnored var recordingStartedAt: Date?
  @ObservationIgnored var recordingPausedAt: Date?
  @ObservationIgnored var recordingPausedDuration: TimeInterval = 0
  @ObservationIgnored var recordingTicker: Task<Void, Never>?
  @ObservationIgnored var levelTicker: Task<Void, Never>?
  @ObservationIgnored var recordingSilenceWatch: VoiceActivitySilenceWatch?
  @ObservationIgnored var recordingSilenceTicker: Task<Void, Never>?
  /// Transcription and summary jobs, with the rules that decide whether a
  /// result still applies.
  @ObservationIgnored let processing = ProcessingService()
  /// Summaries that may still need a background processing window.
  var pendingSummaryJobs: [PendingSummaryJob] = []
  @ObservationIgnored var summaryQueueRunID: UUID?
  @ObservationIgnored var activeSummaryRuns: [UUID: UUID] = [:]
  @ObservationIgnored var summaryBackgroundScheduler: any SummaryBackgroundScheduling = SystemSummaryBackgroundScheduler()
  var backgroundSummaryNotice: String?
  /// Timings for the paths that matter when comparing builds. Holds numbers and
  /// names only, never content.
  @ObservationIgnored let performance = PerformanceLog.shared
  /// The person's own picture and name, shown on Settings and each tab's
  /// top-right button.
  @ObservationIgnored let profile = UserProfile()
  /// CloudKit team sharing. Kept out of the local write path: it runs only when
  /// the person shares something or opens the team list.
  @ObservationIgnored let cloudSharing = CloudSharingService.shared
  @ObservationIgnored var cloudSharePreparation: CloudSharePreparation?
  @ObservationIgnored var cloudShareTask: (id: UUID, task: Task<CloudSharingService.ShareRequest, Error>)?
  /// The share the system sharing sheet is presenting, if any.
  var pendingCloudShare: CloudSharingService.ShareRequest?
  /// A team-sharing message to show, whether a refusal or a failure.
  var cloudShareMessage: String?
  /// What a recording in progress would need to be recovered after a stop.
  @ObservationIgnored var recordingDraft: RecordingDraft?
  /// A finished recording's row and journal entry stay out of every other save
  /// until the capture commit writes both and removes the draft together. A
  /// summary or edit that snapshots the collection in between must not store
  /// half of the capture and leave recovery with nothing to rebuild from.
  @ObservationIgnored var uncommittedRecordingMeetingID: UUID?
  @ObservationIgnored var uncommittedRecordingEntryID: UUID?
  @ObservationIgnored var isRecoveringRecordingDraft = false
  /// Media whose record is already gone but whose files could not be removed.
  /// Kept so the removal can be tried again instead of being dropped silently.
  @ObservationIgnored var pendingMediaDeletions: [PendingMediaDeletion] = []
  @ObservationIgnored var recordingActivity: Activity<MemoraRecordingAttributes>?
  @ObservationIgnored var pendingMeetingNavigationID: UUID?
  /// True when a real save should offer to clear the samples once the capture
  /// sheet has closed, so the alert is not raised while a sheet is dismissing.
  @ObservationIgnored var pendingSampleCleanupSuggestion = false
  @ObservationIgnored let recorder = AudioRecorderService()
  /// Reads a finished answer aloud. Owned here so one reading runs at a time and
  /// the audio session is coordinated with recording and playback.
  @ObservationIgnored let answerSpeech = AnswerSpeechService()

  init() {
    CloudTranscriptionRetirement.migrate()
    let defaults = UserDefaults.standard
    RecordStore.prepare()
    BackupSecureStorage.cleanupStale()
    ProtectedFileMigration.runIfNeeded()
    performance.loadStored()
    let launchStartedAt = Date()

    // The onboarding screen is gone. Keep hasSeenMemoraWelcome as the marker
    // existing users already have; new users first receive the automatic
    // summary preference (loaded before this line), then are marked so weekly
    // reviews continue to run like existing users.
    let previouslySawWelcome = defaults.bool(forKey: StorageKey.hasCompletedOnboarding)
    isFreshInstall = !previouslySawWelcome
    hasCompletedOnboarding = true
    if !previouslySawWelcome {
      defaults.set(true, forKey: StorageKey.hasCompletedOnboarding)
    }
    // Earlier builds stored "personal" or "team"; neither was billed, so they
    // carry over as Pro and the team plan.
    let legacyTier = defaults.string(forKey: StorageKey.planTier)
    let storedPlan = defaults.string(forKey: StorageKey.plan)
      ?? legacyTier.map { $0 == "team" ? MemoraPlan.team.rawValue : MemoraPlan.pro.rawValue }
    plan = storedPlan.flatMap(MemoraPlan.init(rawValue:))
    let loadedLicense = MemoraModel.storedLicense()
    license = loadedLicense
    // The old convenience flag is not evidence of a persisted, valid license.
    let loadedSubscription = storedPlan.flatMap(MemoraPlan.init(rawValue:)) != nil || loadedLicense != nil
    isSubscribed = loadedSubscription
    defaults.set(loadedSubscription, forKey: StorageKey.isSubscribed)
    hasOfferedPlus = defaults.bool(forKey: StorageKey.hasOfferedPlus)
    aiEngine = AIEngine(rawValue: defaults.string(forKey: StorageKey.aiEngine) ?? "") ?? .automatic
    let hasLegacyOpenAI = !(defaults.string(forKey: StorageKey.aiModel(.openAI)) ?? "").isEmpty ||
      KeychainStore.string(forKey: LLMProvider.openAI.keychainAccount)?.isEmpty == false
    let storedProvider = LLMProvider.restored(defaults.string(forKey: StorageKey.aiProvider),
      hasLegacyOpenAIConfiguration: hasLegacyOpenAI)
    aiProvider = storedProvider
    aiModelID = Self.storedModelID(for: storedProvider)
    var composerStoreReadFailed = false
    let composerSnapshot: ComposerDraftSnapshot
    do {
      composerSnapshot = try ComposerDraftStore.load()
    } catch {
      composerSnapshot = ComposerDraftSnapshot()
      let failure = (error as? ComposerDraftStore.Failure) ?? .unavailable
      composerDraftFailure = failure
      composerStoreReadFailed = failure == .unavailable
    }
    composerDraft = composerSnapshot.question
    composerMentions = composerSnapshot.mentions
    composerAttachment = composerSnapshot.attachment?.resolve()
    cloudStorageEnabled = false
    if case .data(let data) = RecordStore.load(StorageKey.account) {
      account = try? JSONDecoder().decode(MemoraAccount.self, from: data)
    }

    var didFindUnreadableData = false
    var didFailToReadStore = composerStoreReadFailed
    var startupReadMilliseconds = 0.0
    var startupDecodeMilliseconds = 0.0
    var startupArchiveMilliseconds = 0.0

    /// Reads a document from the local store, moving any legacy `UserDefaults`
    /// copy across exactly once. The three outcomes are kept apart: absent means
    /// a first run; unreadable means the bytes are set aside and the app says so;
    /// a store failure means the data is left untouched and nothing is written
    /// over it.
    func load<T: Decodable>(_ type: [T].Type, forKey key: String, fallback: [T]) -> [T] {
      let readStartedAt = Date()
      let outcome = RecordStore.load(key)
      startupReadMilliseconds += Date.now.timeIntervalSince(readStartedAt) * 1_000
      switch outcome {
      case .absent:
        return fallback
      case .failed:
        didFailToReadStore = true
        return []
      case .data(let data):
        let decodeStartedAt = Date()
        let decoded = try? JSONDecoder().decode([T].self, from: data)
        startupDecodeMilliseconds += Date.now.timeIntervalSince(decodeStartedAt) * 1_000
        if let stored = decoded {
          return stored
        }
        // The bytes are only removed once the copy beside them is safely stored.
        if RecordStore.quarantine(data, key: key) {
          didFindUnreadableData = true
        } else {
          didFailToReadStore = true
        }
        return []
      }
    }

    var stagedCollections: Set<RecordKind> = []
    func loadArchived<T: Decodable>(_ type: [T].Type, kind: RecordKind, fallback: [T]) -> [T] {
      let startedAt = Date()
      let outcome = RecordStore.loadRecordCollection(kind: kind)
      startupReadMilliseconds += Date.now.timeIntervalSince(startedAt) * 1_000
      switch outcome {
      case .invalid:
        didFailToReadStore = true
        return []
      case .records(let entries):
        let decodeStartedAt = Date()
        let decoder = JSONDecoder()
        var records: [T] = []
        records.reserveCapacity(entries.count)
        for entry in entries {
          guard let record = try? decoder.decode(T.self, from: entry.payload) else {
            startupDecodeMilliseconds += Date.now.timeIntervalSince(decodeStartedAt) * 1_000
            didFailToReadStore = true
            return []
          }
          records.append(record)
        }
        startupDecodeMilliseconds += Date.now.timeIntervalSince(decodeStartedAt) * 1_000
        return records
      case .absent:
        let records = load(type, forKey: kind.collectionKey, fallback: fallback)
        if !records.isEmpty { stagedCollections.insert(kind) }
        return records
      }
    }

    // A first run starts empty. Sample content is only added when the person
    // chooses it from onboarding, so their own records are never mixed with it.
    //
    // Records first come from the row archive; until the first save has staged
    // it, the collection document is still the authority. The rows are read
    // straight into `meetings`, so one edit later does not have to re-encode
    // what was just decoded.
    var stagesRowArchive = false
    let archiveStartedAt = Date()
    let meetingArchiveLoad = RecordStore.loadMeetings()
    startupArchiveMilliseconds += Date.now.timeIntervalSince(archiveStartedAt) * 1_000
    switch meetingArchiveLoad {
    case .records(let records):
      meetings = records
    case .absent:
      // Only a truly absent archive uses the original collection. The first
      // save stages the rows from it, which is why the base is left unset here.
      let original = load([Meeting].self, forKey: StorageKey.meetings, fallback: [])
      meetings = original
      stagesRowArchive = !original.isEmpty
    case .invalid:
      // The archive exists but could not be read. Its bytes are kept untouched;
      // the store is protected instead of rebuilding over it from a fallback.
      didFailToReadStore = true
      meetings = []
    }
    spaces = loadArchived([MemoraSpace].self, kind: .folder, fallback: [])
    documents = loadArchived([MemoraDocument].self, kind: .document, fallback: [])
    mediaIndexEntries = Array(load([MediaIndexEntry].self, forKey: MediaIndexEntry.storageKey,
      fallback: []).prefix(MediaIndexEntry.maximumEntries))
    projectSources = loadArchived([ProjectSource].self, kind: .source, fallback: [])
    autoFilingRules = load([MeetingAutoFilingRule].self, forKey: StorageKey.autoFilingRules, fallback: [])
    projectChats = loadArchived([ProjectChatThread].self, kind: .folderChat, fallback: [])
    webResearchReports = load([WebResearchReport].self, forKey: "memora.webResearch.v1", fallback: [])
    integrationUsage = load([IntegrationUsage].self, forKey: "memora.integrations.usage.v1", fallback: [])
    lifeLogEntries = loadArchived([LifeLogEntry].self, kind: .journal, fallback: [])
    tasks = loadArchived([MemoraTask].self, kind: .task, fallback: [])
    let loadedPeople = loadArchived([Person].self, kind: .person, fallback: [])
    people = loadedPeople
    voiceProfile = load([VoiceProfile].self, forKey: StorageKey.voiceProfile, fallback: []).first
    let loadedSpeakerReference = load([SpeakerProfileReference].self, forKey: StorageKey.speakerProfile, fallback: []).first
    speakerProfileReference = loadedSpeakerReference
    var loadedSpeakerProfile = loadedSpeakerReference.flatMap { try? SpeakerProfileStore.load($0.id) }
    if let reference = loadedSpeakerReference { loadedSpeakerProfile?.isEnabled = reference.isEnabled }
    speakerProfile = loadedSpeakerProfile
    speakerNameHints = load([SpeakerNameHint].self, forKey: SpeakerNameHint.storageKey, fallback: [])
    knownVoices = KnownVoiceStore.loadAll().filter { voice in
      voice.personID.map { id in loadedPeople.contains { $0.id == id } } == true
    }
    let activeJobIDs = load([String].self, forKey: StorageKey.activeJobs, fallback: [])
    processing.restoreInterrupted(activeJobIDs)
    pendingSummaryJobs = load([PendingSummaryJob].self, forKey: StorageKey.pendingSummaryJobs, fallback: [])
    trashedRecords = load([TrashedRecord].self, forKey: StorageKey.trash, fallback: [])
    trashedLifeLogEntries = load(
      [TrashedLifeLogEntry].self,
      forKey: StorageKey.lifeLogTrash,
      fallback: []
    )
    pendingMediaDeletions = load(
      [PendingMediaDeletion].self,
      forKey: StorageKey.pendingMediaDeletions,
      fallback: []
    )
    // The recording draft lives in its own locked-accessible file so a stop
    // during lock can still recover it. Older builds kept it in SQLite; read
    // that legacy copy once and move it out without lowering DB protection.
    var loadedDraft: RecordingDraft?
    var draftUnreadable = false
    var draftReadFailed = false
    var draftDecodeMilliseconds = 0.0
    func decodeRecordingDraft(_ data: Data, quarantine: () -> Bool) {
      let decodeStartedAt = Date()
      let decodedDraft = try? JSONDecoder().decode(RecordingDraft.self, from: data)
      draftDecodeMilliseconds += Date.now.timeIntervalSince(decodeStartedAt) * 1_000
      if var decoded = decodedDraft {
        if decoded.id == nil {
          // A draft from an older build has no id; give it a stable one now so
          // a retry does not make a second record.
          decoded.id = decoded.audioManifest?.recordingID ?? UUID()
        }
        loadedDraft = decoded
      } else if quarantine() {
        draftUnreadable = true
      } else {
        draftReadFailed = true
      }
    }
    var draftLoaded = false
    switch RecordingDraftStore.load() {
    case .data(let draftData):
      draftLoaded = true
      decodeRecordingDraft(draftData) { RecordingDraftStore.quarantine() }
    case .failed:
      draftReadFailed = true
    case .absent:
      break
    }
    if !draftLoaded, !draftReadFailed {
      switch RecordStore.load(StorageKey.recordingDraft) {
      case .absent:
        break
      case .failed:
        draftReadFailed = true
      case .data(let legacyData):
        decodeRecordingDraft(legacyData) { RecordStore.quarantine(legacyData, key: StorageKey.recordingDraft) }
        if let migrated = loadedDraft,
           let encoded = try? RecordStore.encoded(migrated),
           (try? RecordingDraftStore.saveNow(encoded)) != nil {
          try? RecordStore.remove(StorageKey.recordingDraft)
        }
      }
    }
    startupDecodeMilliseconds += draftDecodeMilliseconds
    recordingDraft = loadedDraft
    if draftUnreadable { didFindUnreadableData = true }
    if draftReadFailed { didFailToReadStore = true }

    installedTemplateIDs = defaults.stringArray(forKey: StorageKey.installedTemplates) ?? []
    mailDrafts = load([MailDraft].self, forKey: "memora.mailDrafts.v1", fallback: [])
    companyTemplates = load([CompanyTemplate].self, forKey: "memora.companyTemplates.v1", fallback: [])
    aiHistory = load([AIConversationEntry].self, forKey: StorageKey.aiHistory, fallback: [])
    aiMemories = load([AIMemory].self, forKey: StorageKey.aiMemories, fallback: [])
    customSkills = Array(load([MemoraSkill].self, forKey: StorageKey.customSkills, fallback: []).filter(MemoraSkillMarkdown.valid).prefix(30))
    let skillSelections = load([SkillSelection].self, forKey: StorageKey.skillUsage, fallback: [])
    skillLastSelectedAt = Dictionary(skillSelections.prefix(100).map { ($0.skillID, $0.selectedAt) }, uniquingKeysWith: max)
    customTemplates = load([SummaryMarketTemplate].self, forKey: StorageKey.customTemplates, fallback: [])

    // Protection is decided only once every document has been read, so a failure
    // in the last one (AI history, say) still stops the app from overwriting it.
    isStoreProtected = didFailToReadStore
    if !isStoreProtected {
      RecordArchiveTransaction.backfillLedgerIfNeeded { [weak self] in
        self?.reportLedgerBackfillFailure()
      }
    }

    // Photos that older records held inline are written to files here, after
    // loading, so decoding a document (a backup, say) never writes into the
    // app's folders as a side effect. A record whose photos could not all be
    // written keeps its bytes, so nothing is lost; the person is told.
    var didFailToMigratePhotos = false
    if meetings.contains(where: { $0.legacyPhotoData != nil }) {
      var materialized = meetings
      for index in materialized.indices where materialized[index].legacyPhotoData != nil {
        if !materialized[index].materializeLegacyPhotos() {
          didFailToMigratePhotos = true
        }
      }
      meetings = materialized
    }

    if didFailToReadStore {
      loadFailureMessage = "保存データを読み込めませんでした。データを壊さないため、この起動では保存を停止しています。アプリを再起動してください。"
    } else if didFindUnreadableData {
      loadFailureMessage = "保存されたデータの一部を読み込めませんでした。元のデータは端末に退避しています。"
    } else if didFailToMigratePhotos {
      loadFailureMessage = "古い形式の写真を移行できませんでした。写真は失われないよう記録に残しています。空き容量を確認して、アプリを再起動してください。"
    } else {
      loadFailureMessage = nil
    }

    // Saved transcripts are never rewritten at startup. A transcript recorded
    // by an older build cannot be told apart from real short utterances, so any
    // tidy-up would be a guess over the person's own words.

    // Anything that was mid-processing when the app stopped is offered for
    // retry instead of looking stuck forever. Recording recovery stays ahead
    // of independent maintenance so audio is never delayed by housekeeping.
    recoverInterruptedJobs()
    recoverInterruptedProjectSources(includingPending: true)
    Task { await recoverPendingPDFCopies() }

    // The rows are staged now, off the main thread, rather than inside whatever
    // edit happens to come first: on a large collection that switch would
    // otherwise stall the screen the person just touched.
    if stagesRowArchive, !isStoreProtected, !didFindUnreadableData {
      stageRowArchive()
    }
    if !stagedCollections.isEmpty, !isStoreProtected {
      RecordStore.stageRecordCollections(stagedCollections, onFailure: { [weak self] in
        self?.reportLedgerBackfillFailure()
      })
    }

    // Folders made before colours get one, once.
    fillMissingFolderTones()

    // A recording that was cut off by a stop is recovered as its own record,
    // never re-recorded.
    Task { await recoverRecordingDraft() }

    // The knowledge rows are read after the first screen, not during launch.
    // Derived data never delays a record from opening.
    Task { await loadKnowledge() }

    // Nothing is recording at launch, so no Live Activity should still be up.
    Task { await endStaleLiveActivities() }

    // Calls, route changes, and audio resets pause the recording instead of
    // silently losing it.
    recorder.onInterruption = { [weak self] event in
      self?.handleRecorderInterruption(event)
    }
    recorder.onCheckpoint = { [weak self] in await self?.checkpointRecordingDraft() ?? false }

    // A finished job clears its flag, and the flag is what the next launch
    // reads to decide whether a job was interrupted.
    processing.onActiveIDsChanged = { [weak self] in
      self?.persistInterruptedJobs()
      self?.settleProcessingLeases()
    }

    performance.record("起動（読込）", milliseconds: startupReadMilliseconds)
    performance.record("起動（デコード）", milliseconds: startupDecodeMilliseconds)
    performance.record("起動（会議アーカイブ）", milliseconds: startupArchiveMilliseconds)
    if !isStoreProtected {
      let owners = Set(meetings.map(\.id) + projectSources.map(\.id))
      let lease = SummaryArtifactCache.shared.lease()
      Task { await SummaryArtifactCache.shared.retainOwners(owners, lease: lease) }
    }

    didFindUnreadableStartupData = didFindUnreadableData
    // How long the app needs before the first screen can be drawn, recorded
    // without any of the content that was loaded. Aggregates and maintenance
    // are started from ContentView's task once the first screen has appeared,
    // not from a yield that can run before the first frame.
    performance.record(
      "起動（準備完了まで）",
      milliseconds: Date.now.timeIntervalSince(launchStartedAt) * 1_000,
      count: meetings.count
    )

    // A record the logger writes while the app is open is taken in at once, so
    // it does not wait for the next time the app is activated.
    inboxObserver = NotificationCenter.default.addObserver(
      forName: .autoLifeLogInboxDidChange,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in self?.importAutoLifeLogInbox() }
    }

    localSaveFailureObserver = NotificationCenter.default.addObserver(
      forName: LocalSaveFailure.notification, object: nil, queue: .main
    ) { [weak self] notification in
      guard let message = notification.userInfo?["message"] as? String else { return }
      Task { @MainActor in
        guard let self, self.persistenceFailurePresentation.shouldPresentGlobally else { return }
        self.persistenceFailureMessage = message
      }
    }

    // A tapped task reminder opens the tasks tab with that task's editor.
    taskReminderObserver = NotificationCenter.default.addObserver(
      forName: .taskReminderTapped,
      object: nil,
      queue: .main
    ) { [weak self] note in
      guard let id = note.userInfo?["taskID"] as? UUID else { return }
      Task { @MainActor in
        self?.openTask(id)
      }
    }

    // A day or time zone change moves records between journal days.
    let dayChange: @Sendable (Notification) -> Void = { [weak self] _ in
      Task { @MainActor in
        self?.rebuildLifeLogDays()
        self?.rebuildMeetingAggregates()
      }
    }
    dayChangeObservers = [
      NotificationCenter.default.addObserver(
        forName: .NSCalendarDayChanged, object: nil, queue: .main, using: dayChange
      ),
      NotificationCenter.default.addObserver(
        forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: dayChange
      ),
      NotificationCenter.default.addObserver(
        forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main, using: dayChange
      )
    ]
    restoreActiveAIConversation()
    conversationPersistenceReady = true
  }

  private func applySingleMeetingUpdate(previous: Meeting, updated: Meeting, at index: Int) {
    let id = updated.id
    folderSummaryCache = nil
    folderChatScopeCache.removeAll()
    invalidateSummaryArtifacts(previous: previous, current: updated)
    MemoryRetrievalOrchestrator.invalidate()
    if previous.createdAt != updated.createdAt {
      meetingOrderCache.invalidate()
    } else {
      _ = meetingOrderCache.applyTransientUpdate(meetings: meetings, index: index)
    }
    collectionSearchRevision &+= 1
    recordsPersistenceRevision &+= 1
    librarySearchSnapshot = nil
    homeSearchSnapshot = nil
    folderEntryIndexCache = nil
    folderEntryTreeCache.removeAll()
    meetingSearchTexts.removeValue(forKey: id)
    // Folder/person/date/source aggregates only depend on these fields; a
    // summary, transcript, note, status or title edit leaves the sorted groups
    // and counts untouched.
    let aggregatesAffected = previous.folderIDs != updated.folderIDs
      || previous.createdAt != updated.createdAt
      || previous.participantIDs != updated.participantIDs
      || previous.source != updated.source
    if aggregatesAffected {
      rebuildMeetingAggregates()
    } else if previous.title != updated.title, meetingTitles[id] != nil {
      meetingTitles[id] = updated.title
    }
    invalidatePendingWebhookDeliveries()
    invalidatePendingCloudShare()
  }

  /// Publish one stored record replacement so the collection observer can
  /// update only what that row affects. Any mismatch falls back to the full
  /// rebuild, so callers outside single-row edits keep the existing contract.
  func publishMeetingUpdate(_ candidate: [Meeting], at index: Int, previous: Meeting) {
    pendingSingleMeetingUpdateIndex = index
    pendingSingleMeetingPrevious = previous
    meetings = candidate
    pendingSingleMeetingUpdateIndex = nil
    pendingSingleMeetingPrevious = nil
  }

  private func rebuildMeetingAggregates() {
    // Sorted once, so every group below is already newest first. The groups
    // hold positions in `meetings`, not copies, so the record a group names is
    // read in its current form and a progress tick needs no rebuild.
    let positions = meetings.indices.sorted { meetings[$0].createdAt > meetings[$1].createdAt }
    assignIfChanged(\.markedMeetingDays, Set(positions.map { Calendar.current.startOfDay(for: meetings[$0].createdAt) }))
    var bySpace: [UUID: [Int]] = [:]
    var byPerson: [UUID: [Int]] = [:]
    for position in positions {
      let meeting = meetings[position]
      for spaceID in meeting.folderIDs {
        bySpace[spaceID, default: []].append(position)
      }
      for personID in meeting.participantIDs ?? [] {
        byPerson[personID, default: []].append(position)
      }
    }

    let aggregates = bySpace.mapValues { group in
      SpaceAggregate(
        meetingCount: group.count,
        icons: group.prefix(4).map { meetings[$0].source.icon },
        latestDate: group.first.map { meetings[$0].createdAt }
      )
    }
    // Every assignment redraws each screen that reads the value, and most edits
    // (a progress tick while transcribing, a renamed record) change none of
    // these, so they are only replaced when they differ.
    assignIfChanged(\.spaceAggregates, aggregates)
    assignIfChanged(\.personMeetingCounts, byPerson.mapValues(\.count))
    assignIfChanged(\.meetingIndicesByPerson, byPerson)
    assignIfChanged(
      \.meetingTitles,
      Dictionary(meetings.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
    )
  }

  /// Groups the journal by day once, newest first.
  private func rebuildLifeLogDays() {
    let calendar = Calendar.current
    let grouped = Dictionary(grouping: lifeLogEntries) { calendar.startOfDay(for: $0.occurredAt) }
    let days = grouped
      .map { LifeLogDayGroup(day: $0.key, entries: $0.value.sorted { $0.occurredAt > $1.occurredAt }) }
      .sorted { $0.day > $1.day }
    // A day change that moves nothing leaves the journal as it was.
    assignIfChanged(\.lifeLogDays, days)
    assignIfChanged(\.markedLifeLogDays, Set(grouped.keys))
  }

  private func refreshSampleContentFlag() {
    let hasSamples = meetings.contains { SampleContent.isSample(meetingID: $0.id) }
      || spaces.contains { SampleContent.isSample(spaceID: $0.id) }
      || tasks.contains { SampleContent.isSample(task: $0) }
      || lifeLogEntries.contains { SampleContent.isSample(lifeLogEntry: $0) }
      || people.contains { SampleContent.isSample(personID: $0.id) }
    assignIfChanged(\.hasSampleContent, hasSamples)
  }

  private func assignIfChanged<Value: Equatable>(
    _ keyPath: ReferenceWritableKeyPath<MemoraModel, Value>,
    _ value: Value
  ) {
    if self[keyPath: keyPath] != value {
      self[keyPath: keyPath] = value
    }
  }

  /// Independent work after the first screen appears: derived aggregates,
  /// sample cleanup, trash expiry, media retry, reminders and inbox import
  /// all read already-loaded state and are safe to defer.
  func runDeferredStartupMaintenance() {
    guard !didRunDeferredStartupMaintenance else { return }
    didRunDeferredStartupMaintenance = true
    let startedAt = Date()
    rebuildMeetingAggregates()
    rebuildLifeLogDays()
    refreshSampleContentFlag()
    performance.record(
      "起動（集計）",
      milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
      count: meetings.count
    )
    // Housekeeping reads or removes independent files and documents. Each step
    // yields between stages so the first screen can answer touch and rendering
    // between them instead of waiting for every scan in one main-actor turn.
    Task { @MainActor [weak self] in
      await self?.runDeferredStartupHousekeeping()
    }
  }

  private func runDeferredStartupHousekeeping() async {
    func measure(_ name: String, _ work: () -> Void) {
      let startedAt = Date()
      work()
      performance.record(name, milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000)
    }
    await Task.yield()
    guard !Task.isCancelled else { return }
    measure("保守（ゴミ箱の期限切れ）") { purgeExpiredTrash() }
    await Task.yield()
    guard !Task.isCancelled else { return }
    measure("保守（メディア削除の再試行）") { retryPendingMediaDeletions() }
    await Task.yield()
    guard !Task.isCancelled else { return }
    if !isStoreProtected, !didFindUnreadableStartupData {
      measure("保守（未登録の声サンプル）") { removeUnregisteredVoiceSamples() }
    }
    await Task.yield()
    guard !Task.isCancelled else { return }
    measure("保守（自動日誌の取り込み）") { importAutoLifeLogInbox() }
    await Task.yield()
    guard !Task.isCancelled else { return }
    measure("保守（タスク通知の更新）") { TaskReminderScheduler.refreshAll(tasks) }
    await TaskReminderScheduler.cleanupOrphans(validTaskIDs: Set(tasks.map(\.id)))
    await Task.yield()
    guard !Task.isCancelled else { return }
    measure("保守（Inbox確認）") { scanInboxForAudio() }
  }

  /// Re-reads the on-device documents for pull-to-refresh, so a change written
  /// since launch (a restored backup, say) is picked up. A document that is
  /// missing or unreadable is left as-is rather than cleared.
  func refresh() async {
    // Let every queued save land first, so the reload below cannot read an
    // older copy than what is on screen.
    await RecordStore.flushAsync()
    switch RecordStore.loadMeetings() {
    case .records(let stored):
      meetings = stored
    case .absent:
      if let stored = Self.storedDocument([Meeting].self, forKey: StorageKey.meetings) {
        meetings = stored
      }
    case .invalid:
      // Keep what is already on screen. A damaged archive must not replace it
      // with a fallback, and the store stops accepting writes from here on.
      isStoreProtected = true
    }
    if let stored = Self.storedDocument([MemoraSpace].self, forKey: StorageKey.spaces) {
      spaces = stored
    }
    if let stored = Self.storedDocument([MemoraDocument].self, forKey: StorageKey.documents) {
      documents = stored
    }
    if let stored = Self.storedDocument([LifeLogEntry].self, forKey: StorageKey.lifeLogEntries) {
      lifeLogEntries = stored
    }
    if let stored = Self.storedDocument([MemoraTask].self, forKey: StorageKey.tasks) {
      tasks = stored
    }
    if let stored = Self.storedDocument([Person].self, forKey: StorageKey.people) {
      people = stored
    }
  }

  private static func storedDocument<T: Decodable>(_ type: [T].Type, forKey key: String) -> [T]? {
    guard case .data(let data) = RecordStore.load(key) else { return nil }
    return try? JSONDecoder().decode([T].self, from: data)
  }


  func meetingPosition(_ id: UUID) -> Int? {
    meetingIndex.index(of: id, in: meetings)
  }

  func meeting(id: UUID) -> Meeting? {
    let startedAt = Date()
    let rebuilds = meetingIndex.rebuildCount
    let found = meetingIndex.element(id, in: meetings)
    #if canImport(UIKit)
    if meetingIndex.rebuildCount != rebuilds {
      PerformanceLog.recordFromAnyThread(
        "一覧（会議ID索引生成）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: meetings.count
      )
    }
    #endif
    return found
  }

  /// The text a record is matched against while searching: the same fields on
  /// every screen — title, notes, summary, transcript, and the extracted
  /// sections. It is joined once and reused, so typing does not rebuild every
  /// transcript on each keystroke.
  func searchText(for meeting: Meeting) -> String {
    if let cached = meetingSearchTexts[meeting.id] { return cached }
    let text = MemoraModel.searchableText(of: meeting)
    meetingSearchTexts[meeting.id] = text
    return text
  }

  /// The tasks attached to one meeting, grouped once per change.
  func tasks(forMeeting id: UUID) -> [MemoraTask] {
    // Cache hits must track the same source as misses. Otherwise a view's
    // next evaluation drops its subscription and additions never appear.
    access(keyPath: \.tasks)
    if tasksByMeeting == nil {
      var grouped: [UUID: [MemoraTask]] = [:]
      for task in tasks {
        guard let meetingID = task.meetingID else { continue }
        grouped[meetingID, default: []].append(task)
      }
      tasksByMeeting = grouped
    }
    return tasksByMeeting?[id] ?? []
  }

  /// The journal's records, newest first, sorted once per change.
  var newestLifeLogEntries: [LifeLogEntry] {
    if let newestEntries { return newestEntries }
    let sorted = lifeLogEntries.sorted { $0.occurredAt > $1.occurredAt }
    newestEntries = sorted
    return sorted
  }

  func space(id: UUID) -> MemoraSpace? {
    spaceIndex.element(id, in: spaces)
  }

  /// Drafts are written a moment after typing stops, so a keystroke does not
  /// wait on the store.
  private func scheduleComposerDraftSave() {
    guard composerDraftFailure == nil, !isStoreProtected, !isRestoring else { return }
    composerDraftSaveTask?.cancel()
    composerDraftSaveTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(600))
      guard let self, !Task.isCancelled, self.composerDraftFailure == nil, !self.isStoreProtected, !self.isRestoring else { return }
      if self.composerDraft.isEmpty {
        DraftStore.clear(Self.composerDraftKey)
      } else {
        DraftStore.save(self.composerDraft, key: Self.composerDraftKey)
      }
      self.composerDraftSaveTask = nil
    }
  }

  /// Tells VoiceOver about a change it cannot see, such as a recording that
  /// started or a transcript that finished.
  func announce(_ message: String) {
    UIAccessibility.post(notification: .announcement, argument: message)
  }
}
