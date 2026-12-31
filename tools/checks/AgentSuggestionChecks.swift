import Foundation

@main
struct AgentSuggestionChecks {
  @MainActor static func main() {
    let model = MemoraModel()
    let generic = model.agentPromptSuggestions
    precondition(generic.count == 3 && Set(generic.map(\.id)).count == 3)
    precondition(generic.allSatisfy { $0.sourceTitle == nil })
    precondition(model.selectAgentSuggestion(generic[0]))
    precondition(model.aiMessages == [generic[0].prompt] && model.composerDraft.isEmpty && model.composerFocusRequest == nil)
    precondition(!model.selectAgentSuggestion(generic[0]))
    model.aiMessages = []
    precondition(model.selectAgentSuggestion(generic[1]))
    precondition(model.aiMessages.isEmpty && model.composerFocusRequest != nil)
    let draft = model.composerDraft
    precondition(!model.selectAgentSuggestion(generic[1]) && model.composerDraft == draft)
    model.composerDraft = ""
    model.composerAttachment = "existing attachment"
    precondition(!model.selectAgentSuggestion(generic[1]))
    model.composerAttachment = nil

    var permitted = Meeting(title: "実際の会議", createdAt: Date(timeIntervalSince1970: 10))
    permitted.privacy = RecordPrivacy(classification: .general)
    permitted.privacy.allowsCloudAI = true
    var privateRecord = Meeting(title: "PRIVATE_NO_CONSENT", createdAt: Date(timeIntervalSince1970: 20))
    privateRecord.privacy = RecordPrivacy(classification: .sensitive)
    var sample = permitted
    sample.id = SampleContent.sampleID
    sample.createdAt = Date(timeIntervalSince1970: 30)
    model.meetings = [privateRecord, sample, permitted]
    let personalized = model.agentPromptSuggestions
    precondition(personalized.allSatisfy { $0.sourceRecordID == permitted.id })
    precondition(!personalized.contains { $0.prompt.contains("PRIVATE_NO_CONSENT") })
    precondition(personalized[1].prompt.contains("宛先は推測せず") && personalized[1].prompt.contains("送信はしないで"))

    model.nextMeetingNote = .init(eventID: "event", title: "実際の会議", start: .now.addingTimeInterval(60), recordID: permitted.id)
    if Calendar.current.isDateInToday(.now.addingTimeInterval(60)) {
      let brief = model.agentPromptSuggestions[0]
      precondition(brief.kind == .brief && brief.sendsOnSelection && brief.prompt.contains("実際の会議"))
      precondition(String(localized: brief.title).hasSuffix("の前に、前回の要点は？") && model.agentPromptSuggestions.count == 3)
    }
    model.nextMeetingNote = .init(eventID: "event", title: "PRIVATE_NO_CONSENT", start: .now.addingTimeInterval(60), recordID: privateRecord.id)
    precondition(!model.agentPromptSuggestions.contains { $0.kind == .brief }, "a private note never names itself")
    model.nextMeetingNote = nil

    var task = MemoraTask(id: UUID(), title: "実際の未完了タスク", meetingID: permitted.id, isCompleted: false)
    model.tasks = [task]
    let taskSuggestion = model.agentPromptSuggestions[0]
    precondition(taskSuggestion.kind == .priorities && taskSuggestion.sourceTaskID == task.id)
    model.tasks[0].isCompleted = true
    precondition(!model.selectAgentSuggestion(taskSuggestion))
    task.id = SampleContent.sampleID
    model.tasks = [task]
    precondition(model.agentPromptSuggestions[0].kind == .tasks)
    model.tasks = []

    model.meetings[2].privacy.allowsCloudAI = false
    precondition(!model.selectAgentSuggestion(personalized[0]))
    precondition(model.agentPromptSuggestions.allSatisfy { $0.sourceTitle == nil })
    model.meetings[2] = permitted
    model.meetings[2].title = "Changed after presentation"
    precondition(!model.selectAgentSuggestion(personalized[0]))
    model.meetings = []
    precondition(!model.selectAgentSuggestion(personalized[0]))

    model.currentTeamID = "team"
    precondition(model.agentPromptSuggestions.isEmpty && !model.selectAgentSuggestion(generic[0]))
    model.currentTeamID = nil
    model.aiPersonScopeID = UUID()
    precondition(model.agentPromptSuggestions.isEmpty)
    model.aiPersonScopeID = nil
    model.isRestoring = true
    precondition(model.agentPromptSuggestions.isEmpty)
    model.isRestoring = false
    model.isStoreProtected = true
    precondition(model.agentPromptSuggestions.isEmpty)
    model.isStoreProtected = false
    model.aiMessages = ["settled conversation"]
    precondition(!model.selectAgentSuggestion(generic[0]))
    model.aiMessages = []
    model.isAIChatResponding = true
    precondition(!model.selectAgentSuggestion(generic[0]))

    let bounded = AgentPromptSuggestion.make(recordID: permitted.id, recordTitle: "\n" + String(repeating: "字", count: 500))
    precondition((bounded[0].sourceTitle?.count ?? 0) <= 100)
    precondition(AgentPromptSuggestion.make(recordTitle: "orphan").allSatisfy { $0.sourceTitle == nil })
    precondition(AgentPromptSuggestion.make(recordID: permitted.id, recordTitle: "  \n ").allSatisfy { $0.sourceRecordID == nil })

    // The knowledge suggestion is a draft-only prompt, never an auto-send.
    let knowledge = AgentPromptSuggestion.knowledge
    precondition(knowledge.kind == .knowledge)
    precondition(!knowledge.sendsOnSelection)
    precondition(!knowledge.prompt.isEmpty)
    precondition(String(localized: knowledge.title) == "決定の変更を確認する")
    print("Agent suggestions: production dispatch/staging, privacy, workspace, samples, stale sources, draft protection and the knowledge suggestion passed")
  }
}
