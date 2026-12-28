import Foundation

/// One turn in the Ask AI chat.
struct AIChatMessage: Identifiable, Hashable {
  enum Role: Hashable {
    case user
    case assistant
  }

  var id = UUID()
  var role: Role
  var text: String
  /// Set when the answer could not be produced, so failure is never shown
  /// or reused as an answer.
  var failure: AIAnswerFailure?
  var generatedUI: JSONRenderSnapshot?
  var attachment: AIAttachment?
  var mentions: [ComposerMention] = []
  /// Per-turn explicit selection; the persisted chat-history format stays unchanged.
  var pluginIDs: [String] = []
  /// Original send conditions kept so a failed turn can be retried faithfully.
  var webSearchRequested = false
  var personScopeID: UUID?
  var interfaceTaskIDs: Set<UUID> = []
  var interfaceProjectIDs: Set<UUID> = []
  var interfaceWorkspaceID: String?
  var calendarReadSnapshot: AICalendarReadSnapshot?
  var mcpResultAuthorizationIDs: Set<UUID> = []
  var gmailResultAuthorizationIDs: Set<UUID> = []
  var projectSourceReferences: [AgentSourceReference] = []
  var sourceCitations: [ProjectCitation] = []
  var attachmentCitations: [AIAttachmentCitation] = []
  var artifactProvenance: ArtifactProvenance?
  var cloudProvenance: AIConversationProvenance?
  var cloudAuthorizationTargets: Set<RecordPrivacyTarget>?
  /// What produced the answer: the scope, engine, model, and time. Shown
  /// instead of an invented reasoning trace.
  var details: AIAnswerDetails?
  /// The records the answer was built from. Empty when nothing grounded it,
  /// such as the fallback shown when no engine can run.
  var sources: [AIChatSource] = []
  /// What the agent did on the way to this reply, in order.
  var agentSteps: [AgentStep] = []
  /// Documents the agent made in this reply.
  var documentIDs: [UUID] = []
  var createdTaskIDs: [UUID] = []
  var webResearchReportIDs: [UUID] = []
  /// True while the reply is still being formed.
  var isThinking = false
  /// True when the person stopped this reply while it was being written.
  var wasStopped = false
  var createdAt = Date.now
  /// When the reply settled, for "4秒で回答".
  var finishedAt: Date?
  /// The words the records were searched with, shown at the top of the trace.
  var traceQuery: String?
  /// True for a reply the agent wrote, whose steps can change data.
  var isAgentReply = false
  /// The model's own reasoning, only when the provider returned it.
  var reasoning = ""
  /// True once the record search for an answer has finished.
  var searchFinished = false
  /// True only after a tool confirms that a change was saved.
  var didChangeData = false
  /// A dispatched external change or interrupted run needs checking before retry.
  var hasUnconfirmedDataChange = false

  /// How long the reply took, in whole seconds, once it has settled.
  var elapsedSeconds: Int? {
    finishedAt.map { max(1, Int($0.timeIntervalSince(createdAt).rounded())) }
  }
}

extension AIChatMessage {
  /// A settled reply that failed, kept as a failure instead of answer text.
  static func failed(_ failure: AIAnswerFailure) -> AIChatMessage {
    var message = AIChatMessage(role: .assistant, text: "")
    message.failure = failure
    message.finishedAt = .now
    return message
  }
}
