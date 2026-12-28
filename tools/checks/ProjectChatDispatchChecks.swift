import Foundation

@main
@MainActor
struct ProjectChatDispatchChecks {
  static func main() async {
    let model = MemoraModel()
    let id = UUID(), project = UUID()
    let saved = ProjectChatTurn(role: .assistant, text: "保存済みの回答")
    model.projectChats = [ProjectChatThread(id: id, projectID: project, title: "架空", messages: [saved])]

    model.suspendNextContext = true
    precondition(model.sendProjectChat(id, question: "old-context"))
    let oldContextJob = model.projectChatJobs[id]!
    await until { model.contextContinuation != nil }
    model.cancelProjectChat(id)
    precondition(model.sendProjectChat(id, question: "replacement"))
    let replacementID = model.projectChat(id: id)!.pendingMessageID!
    let replacementJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["replacement"] != nil }
    let continuation = model.contextContinuation
    model.contextContinuation = nil
    continuation?.resume()
    await oldContextJob.value
    precondition(AIEngineService.requests == ["replacement"])
    precondition(model.projectChatRequestIDs[id] == replacementID && model.projectChatJobs[id] != nil)
    precondition(model.projectChatBusyIDs.contains(id) && model.projectChatPartialAnswers[id] == "partial replacement")
    AIEngineService.finish("replacement", text: "新しい完了回答")
    await replacementJob.value
    precondition(model.projectChat(id: id)?.messages.last?.text == "新しい完了回答")
    precondition(!model.projectChatBusyIDs.contains(id) && model.projectChatJobs[id] == nil)
    precondition(model.projectChat(id: id)?.messages.first == saved)

    precondition(model.sendProjectChat(id, question: "old-workspace"))
    let oldWorkspaceJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["old-workspace"] != nil }
    let oldGeneration = model.aiWorkspaceGeneration
    model.currentTeamID = "fixture-B"
    model.invalidateAIWorkspaceExecution()
    model.currentTeamID = nil
    model.invalidateAIWorkspaceExecution()
    precondition(model.aiWorkspaceGeneration != oldGeneration)
    precondition(model.projectChat(id: id)?.pendingMessageID == nil)
    precondition(model.sendProjectChat(id, question: "returned-workspace"))
    let returnedJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["returned-workspace"] != nil }
    let messagesBeforeLateReply = model.projectChat(id: id)!.messages
    // Deliver callbacks from the current task to avoid relying solely on the
    // cancelled flag of the original provider task.
    AIEngineService.callbacks["old-workspace"]?("stale text")
    AIEngineService.finish("old-workspace", text: "stale final")
    await oldWorkspaceJob.value
    precondition(model.projectChat(id: id)?.messages == messagesBeforeLateReply)
    precondition(model.projectChatPartialAnswers[id] == "partial returned-workspace")
    precondition(model.projectChatBusyIDs.contains(id) && model.projectChatJobs[id] != nil)
    AIEngineService.finish("returned-workspace", text: "戻った後の回答")
    await returnedJob.value
    precondition(model.projectChat(id: id)?.messages.last?.text == "戻った後の回答")

    precondition(model.sendProjectChat(id, question: "deleted"))
    let deletedJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["deleted"] != nil }
    precondition(model.deleteProjectChat(id))
    AIEngineService.callbacks["deleted"]?("must not reappear")
    AIEngineService.finish("deleted", text: "must not recreate deleted chat")
    await deletedJob.value
    precondition(model.projectChats.isEmpty && model.projectChatJobs.isEmpty && model.projectChatRequestIDs.isEmpty)
    precondition(model.projectChatStages.isEmpty && model.projectChatPartialAnswers.isEmpty && model.projectChatBusyIDs.isEmpty)
    precondition(AIEngineService.pending.isEmpty)

    // An identical thread is already stored; it is not encoded or reassigned
    // again, while a real edit still persists once.
    let stable = MemoraModel()
    let stableID = UUID()
    let stableThread = ProjectChatThread(id: stableID, projectID: UUID(), title: "変化なし")
    stable.projectChats = [stableThread]
    precondition(stable.storeProjectChat(stableThread) && stable.persistCalls == 0)
    var editedThread = stableThread
    editedThread.title = "変更あり"
    precondition(stable.storeProjectChat(editedThread) && stable.persistCalls == 1)
    precondition(stable.storeProjectChat(editedThread) && stable.persistCalls == 1)
    precondition(stable.projectChat(id: stableID)?.title == "変更あり")

    // A failed write must not look sent, start a model request, or resurrect a
    // deleted chat; in-memory state changes only after persistence succeeds.
    let failing = MemoraModel()
    let failID = UUID(), failProject = UUID()
    failing.projectChats = [ProjectChatThread(id: failID, projectID: failProject, title: "保存失敗")]
    failing.canPersist = false
    precondition(!failing.sendProjectChat(failID, question: "must-not-send"))
    precondition(failing.projectChat(id: failID)?.messages.isEmpty == true)
    precondition(failing.projectChat(id: failID)?.pendingMessageID == nil)
    precondition(failing.projectChatBusyIDs.isEmpty && failing.projectChatJobs.isEmpty)
    precondition(failing.projectChatRequestIDs.isEmpty && failing.projectChatStages.isEmpty)
    precondition(failing.projectChatPartialAnswers.isEmpty && AIEngineService.pending["must-not-send"] == nil)
    precondition(!failing.deleteProjectChat(failID))
    precondition(failing.projectChat(id: failID)?.title == "保存失敗")
    precondition(!failing.renameProjectChat(failID, title: "保存されない名前"))
    precondition(failing.projectChat(id: failID)?.title == "保存失敗")
    failing.canPersist = true
    precondition(failing.renameProjectChat(failID, title: "保存された名前"))
    precondition(failing.projectChat(id: failID)?.title == "保存された名前")

    let target = ProjectCitation.Target.meeting(UUID())
    let photo = ProjectCitation(target: target, title: "ホワイトボード", excerpt: "端末内の写真の文字",
      photo: .init(name: "private.jpg", byteCount: 1_024, modifiedAt: .now, textReadAt: .now))
    let ordinary = ProjectCitation(target: target, title: "議事録", excerpt: "参照を許可した資料の文字")
    let localTurn = ProjectChatTurn(role: .assistant, text: photo.excerpt, contextReferences: [photo])
    model.projectChats = [ProjectChatThread(id: id, projectID: project, title: "会話",
      messages: [ProjectChatTurn(role: .user, text: "写真の確認"), localTurn])]
    model.contextReferences = [ordinary]
    precondition(model.sendProjectChat(id, question: "local-follow-up"))
    let localJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["local-follow-up"] != nil }
    precondition(AIEngineService.histories["local-follow-up"]?.contains(photo.excerpt) == true)
    AIEngineService.finish("local-follow-up", text: "写真を含む会話の続き")
    await localJob.value
    let derivedTurn = model.projectChat(id: id)?.messages.last
    precondition(derivedTurn?.contextReferences == [ordinary, photo] && derivedTurn?.cloudReplayAuthorizationVersion == nil)

    model.revokedEvidence = [photo]
    precondition(model.sendProjectChat(id, question: "after-revocation"))
    let revokedJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["after-revocation"] != nil }
    precondition(AIEngineService.histories["after-revocation"] == "")
    AIEngineService.finish("after-revocation", text: ordinary.excerpt)
    await revokedJob.value

    model.askAIConfiguration.engine = .cloud
    precondition(model.sendProjectChat(id, question: "cloud-follow-up", allowsPaidRequest: true))
    let cloudJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["cloud-follow-up"] != nil }
    precondition(AIEngineService.histories["cloud-follow-up"] == "")
    AIEngineService.finish("cloud-follow-up", text: ordinary.excerpt)
    await cloudJob.value
    precondition(model.projectChat(id: id)?.messages.last?.cloudReplayAuthorizationVersion == 1)
    precondition(model.sendProjectChat(id, question: "authorized-cloud-follow-up", allowsPaidRequest: true))
    let replayJob = model.projectChatJobs[id]!
    await until { AIEngineService.pending["authorized-cloud-follow-up"] != nil }
    precondition(AIEngineService.histories["authorized-cloud-follow-up"]?.contains("ユーザー: cloud-follow-up") == true)
    AIEngineService.finish("authorized-cloud-follow-up", text: ordinary.excerpt)
    await replayJob.value

    // Changing the folder's AI scope while an answer is streaming revokes the
    // evidence before more partial text or the final answer can be published.
    let scopeModel = MemoraModel()
    let scopeChat = UUID(), scopeProject = UUID()
    let scopedCitation = ProjectCitation(target: .meeting(UUID()), title: "対象の議事録", excerpt: "範囲変更前の根拠")
    scopeModel.contextReferences = [scopedCitation]
    scopeModel.projectChats = [ProjectChatThread(id: scopeChat, projectID: scopeProject, title: "範囲変更")]
    precondition(scopeModel.sendProjectChat(scopeChat, question: "scope-change"))
    let scopeJob = scopeModel.projectChatJobs[scopeChat]!
    await until { AIEngineService.pending["scope-change"] != nil }
    AIEngineService.callbacks["scope-change"]?("partial before scope change")
    precondition(scopeModel.projectChatPartialAnswers[scopeChat] == "partial before scope change")
    scopeModel.revokedEvidence = [scopedCitation]
    AIEngineService.callbacks["scope-change"]?("stale after scope change")
    precondition(scopeModel.projectChatPartialAnswers[scopeChat] == "partial before scope change")
    AIEngineService.finish("scope-change", text: "範囲外の根拠を含む回答")
    await scopeJob.value
    precondition(scopeModel.projectChat(id: scopeChat)?.messages.last?.text != "範囲外の根拠を含む回答")
    precondition(scopeModel.projectChat(id: scopeChat)?.lastFailure?.contains("資料の許可が変更") == true)
    precondition(scopeModel.projectChat(id: scopeChat)?.pendingMessageID == nil)
    precondition(!scopeModel.projectChatBusyIDs.contains(scopeChat) && scopeModel.projectChatJobs[scopeChat] == nil)
    print("ProjectChatDispatchChecks: passed (production dispatch, generation, mid-stream scope revocation, transitive evidence, cloud replay; model and persistence fixtures)")
  }

  private static func until(_ predicate: () -> Bool) async {
    for _ in 0..<10_000 {
      if predicate() { return }
      await Task.yield()
    }
    preconditionFailure("Mock request did not arrive")
  }
}

// Only dependency surfaces are mocked; the send, cancellation, generation and
// cleanup implementations are compiled directly from the app extensions.
@MainActor
final class MemoraModel {
  enum StorageKey { static let projectChats = "isolated-fixture" }
  var projectChats: [ProjectChatThread] = []
  var pendingUndo: UndoAction?
  func scheduleUndo(_ action: UndoAction) { pendingUndo = action }
  var aiWorkspaceGeneration = UUID()
  var projectChatRequestIDs: [UUID: UUID] = [:]
  var projectChatJobs: [UUID: Task<Void, Never>] = [:]
  var projectChatBusyIDs: Set<UUID> = []
  var projectChatStages: [UUID: String] = [:]
  var projectChatPartialAnswers: [UUID: String] = [:]
  var currentTeamID: String?
  var isRestoring = false
  var isStoreProtected = false
  func isStoreWritable() -> Bool { !isStoreProtected }
  var activeNavigationPath: [LibraryRoute] = []
  var projectsPath: [LibraryRoute] = []
  var homePath: [LibraryRoute] = []
  var libraryPath: [LibraryRoute] = []
  var isSearchActive = false
  var selectedTab = RootTab.library
  var askAIConfiguration = MockConfiguration()
  var enabledAgentTools: [AgentTool] = []
  var suspendNextContext = false
  var contextContinuation: CheckedContinuation<Void, Never>?
  var contextReferences: [ProjectCitation] = []
  var revokedEvidence: Set<ProjectCitation> = []

  var canPersist = true
  var persistCalls = 0
  func persistNow(_ value: [ProjectChatThread], forKey: String, timingLabel: String? = nil) -> Bool {
    persistCalls += 1
    return canPersist
  }
  func space(id: UUID) -> MockProject? { MockProject(name: "架空プロジェクト") }
  func projectContext(question: String, projectID: UUID, cloud: Bool, budget: Int,
    selectedTargets: Set<ProjectCitation.Target>? = nil) async -> ProjectContextBuilder.Context {
    if suspendNextContext {
      suspendNextContext = false
      await withCheckedContinuation { contextContinuation = $0 }
    }
    return .init(text: "架空の資料", used: contextReferences)
  }
  func projectEvidenceStillAvailable(_ references: [ProjectCitation], projectID: UUID, cloud: Bool) async -> Bool {
    revokedEvidence.isDisjoint(with: references)
  }
  func projectCitationAllowed(_ citation: ProjectCitation, projectID: UUID, cloud: Bool) -> Bool {
    !revokedEvidence.contains(citation)
  }
  func projectMentionSelection(_ ids: [String], projectID: UUID) -> ProjectMentionSelection? {
    guard ids.isEmpty else { return nil }
    return ProjectMentionSelection(pluginIDs: [], toolNames: ProjectMentionSelection.readingTools, guidance: "")
  }
  func answerProjectAgent(question: String, projectID: UUID, llm: MockLLM,
    initialContext: ProjectContextBuilder.Context, history: String, selection: ProjectMentionSelection,
    historyEvidence: [ProjectCitation], characterBudget: Int,
    isCurrent: @escaping @MainActor () -> Bool, onText: @escaping @MainActor (String) -> Void,
    onStage: @escaping @MainActor (String) -> Void) async -> ScopedAgentAnswer {
    preconditionFailure("This fixture must not invoke a tool-calling model")
  }
}

enum RootTab { case home, library, journal, askAI }
enum LibraryRoute: Equatable { case projectChat(UUID), space(UUID), projectChats(UUID?) }
enum AgentTool: String { case searchRecords = "search_records", readRecord = "read_record", listTasks = "list_tasks", readKnowledge = "read_knowledge" }
struct MockProject { var name: String }
struct MockLLM { var supportsToolCalling = false; var isMemoraIntelligence = false }
struct MockConfiguration { var engine = MockEngine.local; var llm = MockLLM() }
enum MockEngine { case local, cloud; var label: String { "fixture" } }
enum ProjectContextBuilder {
  struct Context { var text: String; var used: [ProjectCitation] }
  static func cited(_ text: String, from: [ProjectCitation]) -> [ProjectCitation] { [] }
}

enum ContextTaskKind { case agent }
@MainActor
enum AIEngineService {
  static var pending: [String: CheckedContinuation<AIAnswerResult, Never>] = [:]
  static var callbacks: [String: @MainActor (String) -> Void] = [:]
  static var requests: [String] = []
  static var histories: [String: String] = [:]
  static func effectiveEngine(_ engine: MockEngine) -> MockEngine { engine }
  static func contextCharacterLimit(for engine: MockEngine) -> Int { 10_000 }
  static func contextCharacterLimit(for engine: MockEngine, llm: MockLLM, task: ContextTaskKind) -> Int { 10_000 }
  static func modelLabel(engine: MockEngine, llm: MockLLM) -> String? { nil }
  static func answer(engine: MockEngine, llm: MockLLM, question: String, scopeLabel: String, context: String,
                     history: String, onText: (@MainActor (String) -> Void)?, authorize: (@MainActor () -> Bool)? = nil) async -> AIAnswerResult {
    requests.append(question)
    histories[question] = history
    callbacks[question] = onText
    onText?("partial " + question)
    return await withCheckedContinuation { pending[question] = $0 }
  }
  static func finish(_ question: String, text: String) {
    let continuation = pending.removeValue(forKey: question)
    callbacks.removeValue(forKey: question)
    continuation?.resume(returning: .answer(text))
  }
}
