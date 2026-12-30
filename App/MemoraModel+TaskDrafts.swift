import Foundation
import FoundationModels

/// Drafts prepared before anyone asks: a next step that needs a text or slides
/// gets one, made from the meeting and what its folder already knows. A draft
/// stays on this iPhone and is never sent to a person.
extension MemoraModel {
  func taskDraft(for taskID: UUID) -> MemoraDocument? {
    documents.first { $0.draftOrigin?.taskID == taskID }
  }

  func taskDraftKind(for task: MemoraTask) -> MemoraDocumentKind? {
    guard currentTeamID == nil, !task.isCompleted, let meetingID = task.meetingID,
          let source = meeting(id: meetingID),
          source.createdAt.timeIntervalSinceNow > -3 * 24 * 60 * 60,
          isOwnTask(task), !SampleContent.isSample(task: task),
          !TaskDraftPreferences.isDeclined(task.id) else { return nil }
    return TaskDraftPlanner.kind(title: task.title, detail: task.detail)
  }

  /// The steps of one meeting that would get a draft next.
  func taskDraftCandidates(meetingID: UUID) -> [MemoraTask] {
    let all = tasks(forMeeting: meetingID)
    let existing = all.filter {
      taskDraft(for: $0.id) != nil || TaskDraftPreferences.isDeclined($0.id)
    }.count
    let open = all.filter { taskDraft(for: $0.id) == nil && taskDraftKind(for: $0) != nil }
    let chosen = TaskDraftPlanner.choose(open.map {
      .init(id: $0.id, title: $0.title, detail: $0.detail, dueDate: $0.dueDate ?? $0.suggestedDueDate)
    }, existing: existing)
    return chosen.compactMap { candidate in open.first { $0.id == candidate.id } }
  }

  /// Called after a summary is saved and when its page opens. Does nothing
  /// until the person has said yes, and never goes back over old meetings.
  func prepareTaskDrafts(meetingID: UUID) {
    guard TaskDraftCenter.shared.choice == .on, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let meeting = meeting(id: meetingID), !SampleContent.isSample(meetingID: meetingID),
          !meeting.summary.isEmpty, meeting.createdAt.timeIntervalSinceNow > -3 * 24 * 60 * 60 else { return }
    // Without a permitted model or room this month, stay quiet.
    let engine = taskDraftDestination(for: meeting, userInitiated: false)
    guard engine != .unavailable, engine != .cloud || TaskDraftPreferences.hasRoom() else { return }
    for task in taskDraftCandidates(meetingID: meetingID)
    where !TaskDraftCenter.shared.preparing.contains(task.id) && TaskDraftCenter.shared.failures[task.id] == nil {
      makeTaskDraft(task.id, userInitiated: false)
    }
  }

  /// Where a draft for this step would be made. Exposed so the offer explains
  /// the same destination the writer will actually use.
  func taskDraftDestination(for task: MemoraTask, userInitiated: Bool) -> TaskDraftEnginePolicy.Choice {
    guard let meetingID = task.meetingID, let meeting = meeting(id: meetingID) else { return .unavailable }
    return taskDraftDestination(for: meeting, userInitiated: userInitiated)
  }

  /// `userInitiated` is a person pressing a button for this very step.
  func makeTaskDraft(_ taskID: UUID, userInitiated: Bool) {
    let center = TaskDraftCenter.shared
    guard !center.preparing.contains(taskID), taskDraft(for: taskID) == nil else { return }
    center.begin(taskID)
    center.enqueue { [weak self] in
      guard let self else { return }
      let activity = BackgroundActivity(name: "MemoraTaskDraft")
      defer { activity.end() }
      center.finish(taskID, failure: await self.writeTaskDraft(taskID, userInitiated: userInitiated))
    }
  }

  /// Removes the draft and does not make another for the same step.
  func declineTaskDraft(_ taskID: UUID) {
    TaskDraftPreferences.decline(taskID)
    TaskDraftCenter.shared.finish(taskID)
    if let document = taskDraft(for: taskID) { deleteDocument(document.id) }
  }

  /// Returns the reason when nothing was made.
  private func writeTaskDraft(_ taskID: UUID, userInitiated: Bool) async -> String? {
    guard currentTeamID == nil, !isRestoring, isStoreWritable(),
          let task = tasks.first(where: { $0.id == taskID }), let kind = taskDraftKind(for: task),
          let meetingID = task.meetingID, let meeting = meeting(id: meetingID) else { return "宿題が変わったため、作りませんでした。" }
    let choice = taskDraftDestination(for: meeting, userInitiated: userInitiated)
    guard choice != .unavailable else {
      return "このiPhoneのAIを使えず、クラウドにも送れないため、下書きを作れませんでした。"
    }
    let usesCloud = choice == .cloud
    if usesCloud {
      guard TaskDraftPreferences.hasRoom() else { return "今月の上限まで作りました。" }
    }
    let llm = settingsAIConfiguration.llm
    let workspaceGeneration = aiWorkspaceGeneration
    let system = TaskDraftPrompt.instructions(for: kind)
    let room = AIEngineService.contextCharacterLimit(for: usesCloud ? .cloud : .foundation, llm: llm, task: .presentation)
    let limit = max(600, min(24_000, room - system.count))
    let material = taskDraftMaterial(task, meeting: meeting, kind: kind, usesCloud: usesCloud, limit: limit)
    let prompt = TaskDraftPrompt.text(material.material, limit: limit)
    let isCurrent: @MainActor () -> Bool = { [weak self] in
      guard let self, self.aiWorkspaceGeneration == workspaceGeneration, self.currentTeamID == nil,
            !self.isRestoring, !self.isStoreProtected, self.tasks.contains(where: { $0.id == taskID }),
            let current = self.meeting(id: meetingID) else { return false }
      return !usesCloud || RecordAccessPolicy.allowsSummary(current.effectivePrivacy, userInitiated: userInitiated)
    }

    var result: AIAnswerResult = .failure(.noEngine)
    #if DEBUG
    if let fixture = TaskDraftDebugFixture.mode {
      if fixture == .failure { return "見本の失敗です。" }
      await TaskDraftDebugFixture.pauseIfNeeded()
      if usesCloud { TaskDraftPreferences.countOne() }
      result = .answer(TaskDraftDebugFixture.text(for: kind))
    } else {
      result = await taskDraftAnswer(usesCloud: usesCloud, llm: llm, system: system, prompt: prompt,
                                     kind: kind, authorize: isCurrent)
    }
    #else
    result = await taskDraftAnswer(usesCloud: usesCloud, llm: llm, system: system, prompt: prompt,
                                   kind: kind, authorize: isCurrent)
    #endif
    guard isCurrent() else { return "内容が変わったため、作りませんでした。" }
    guard let text = result.text else { return result.failure?.message ?? "下書きが届きませんでした。" }
    guard var document = TaskDraftParser.document(from: text, kind: kind, fallbackTitle: task.title) else {
      return "下書きの形が整いませんでした。"
    }
    document.spaceID = meeting.spaceID
    document.sourceRecordIDs = [meetingID]
    #if DEBUG
    if TaskDraftDebugFixture.isEnabled {
      document.createdAt = TaskDraftDebugFixture.referenceDate
      document.updatedAt = TaskDraftDebugFixture.referenceDate
    }
    #endif
    document.draftOrigin = MemoraDocument.DraftOrigin(taskID: taskID, meetingID: meetingID,
      taskTitle: task.title, meetingTitle: meeting.displayTitle, modelTitle: material.previous?.displayTitle)
    return addDocument(document) ? nil : "保存できませんでした。"
  }

  private func taskDraftAnswer(usesCloud: Bool, llm: LLMSelection, system: String, prompt: String,
                               kind: MemoraDocumentKind,
                               authorize: @escaping @MainActor () -> Bool) async -> AIAnswerResult {
    if usesCloud {
      TaskDraftPreferences.countOne()
      return await CloudAIService.complete(system: system, user: prompt, llm: llm,
        entry: kind == .slides ? .slides : .work, maximumOutputTokens: 4_000, authorize: authorize)
    }
    let session = LanguageModelSession(instructions: system)
    do {
      return .answer(try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.3)).content)
    } catch {
      return .failure(FoundationModelFailure.reason(for: error))
    }
  }

  /// The person's own AI setting, unless this record may not leave the iPhone.
  /// Then the model on the iPhone is used, or none.
  private func taskDraftDestination(for meeting: Meeting, userInitiated: Bool) -> TaskDraftEnginePolicy.Choice {
    let configuration = settingsAIConfiguration
    let effective = AIEngineService.effectiveEngine(configuration.engine)
    let cloudAllowed = RecordAccessPolicy.allowsSummary(meeting.effectivePrivacy, userInitiated: userInitiated)
    return TaskDraftEnginePolicy.choose(
      configurationUsesCloud: effective == .cloud || effective == .memora,
      cloudAllowed: cloudAllowed,
      onDeviceAvailable: taskDraftOnDeviceAvailable
    )
  }

  private var taskDraftOnDeviceAvailable: Bool {
    #if DEBUG
    if TaskDraftDebugFixture.isEnabled { return true }
    #endif
    return SystemLanguageModel.default.isAvailable
  }

  private func taskDraftMaterial(_ task: MemoraTask, meeting: Meeting, kind: MemoraDocumentKind, usesCloud: Bool,
                                 limit: Int) -> (material: TaskDraftPrompt.Material, previous: MemoraDocument?) {
    let purpose: RecordAccessPolicy.Purpose = usesCloud ? .cloudAI : .onDeviceAI
    let folderIDs = Set(meeting.folderIDs)
    var background: [String] = []
    if isKnowledgeLoaded, !folderIDs.isEmpty {
      let scope = KnowledgeScopeBuilder.folder(folderIDs, meetings: meetings, sources: projectSources, workspaceID: currentTeamID)
      background = knowledgeContextPack(scope: scope, question: task.title, purpose: purpose).lines.map { line in
        let label = switch line.role {
        case .decision: "決定"
        case .openQuestion: "まだ決まっていないこと"
        case .proposal: "案"
        case .risk: "気になる点"
        case .change: "変わったこと"
        case .disputed: "食い違い"
        case .fact: "わかっていること"
        }
        let changed = line.previousValue.map { "（前は「\($0)」）" } ?? ""
        return "\(label) \(MinutesDateFormat.shortDate(line.date)) \(line.subject): \(line.value)\(changed)"
      }
    }
    // Only the shape of an earlier document is copied. For the cloud, every
    // record behind it must also be allowed out.
    let previous = documents
      .filter { document in
        guard document.kind == kind, document.draftOrigin == nil, document.companyTemplateID == nil,
              let folder = document.spaceID, folderIDs.contains(folder) else { return false }
        guard usesCloud else { return true }
        let sources = document.sourceRecordIDs ?? []
        return !sources.isEmpty && sources.allSatisfy { allowsRecordAccess($0, purpose: .cloudAI) }
      }
      .max { $0.updatedAt < $1.updatedAt }
    let segments = meeting.transcript.map { (speaker: usesCloud ? "話者" : $0.speaker, text: $0.text) }
    return (TaskDraftPrompt.Material(
      taskTitle: task.title,
      taskDetail: task.detail,
      due: task.dueDate.map { MinutesDateFormat.shortDate($0) } ?? task.dueDatePhrase,
      meetingTitle: meeting.displayTitle,
      meetingDate: MinutesDateFormat.shortDate(meeting.createdAt),
      summary: meeting.summary,
      decisions: meeting.decisions,
      openQuestions: meeting.openQuestions,
      spoken: TaskDraftPrompt.spokenLines(about: task.title, in: segments, maximumCharacters: min(3_000, limit / 4)),
      background: background,
      previousTitle: previous?.displayTitle,
      previousBody: previous.map { $0.kind == .slides ? DocumentSlide.outline(of: $0.slides) : $0.markdown }
    ), previous)
  }
}
