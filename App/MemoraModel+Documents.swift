import Foundation

// Documents: written documents and slides made from the records.
extension MemoraModel {
  /// Imported sources can share a restored file with an Office artifact.
  var retainedOfficeFileReferences: Set<String> {
    Set(documents.flatMap(\.artifactFileReferences) + companyTemplates.map(\.fileReference))
  }

  func document(from message: AIChatMessage, exportedAnswer: String? = nil) -> MemoraDocument {
    let question: String?
    if let index = aiMessages.firstIndex(where: { $0.id == message.id }) {
      question = aiMessages[..<index].last { $0.role == .user }?.text
    } else {
      question = nil
    }
    return AIAnswerDocumentBuilder.make(message: message, question: question, provenance: artifactProvenance(for: message),
      exportedAnswer: exportedAnswer)
  }

  func document(id: UUID) -> MemoraDocument? {
    documents.first { $0.id == id }
  }

  /// Stores a new document and waits for the write, so the agent only reports
  /// a document as made once it is really saved.
  @discardableResult
  func addDocument(_ document: MemoraDocument) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), document.hasValidRevisions,
          document.presentationPlan?.isValid(for: document.slides) ?? true, document.provenance?.isValid ?? true,
          document.provenance.map({ $0.workspaceID == currentTeamID }) ?? true else { return false }
    // A document made inside a project stays in that project's workspace. A
    // document without a project is an ordinary Library page. New items record
    // this once; later moves keep the decision.
    var stored = document
    if stored.libraryVisibility == nil {
      stored.libraryVisibility = stored.spaceID == nil ? .visible : .projectOnly
    }
    var candidate = documents
    candidate.insert(stored, at: 0)
    let success = persistBatch {
      [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))]
    }
    guard success else { return false }
    documents = candidate
    return true
  }

  /// Creates an empty page and saves it through the existing document path.
  /// Returns the saved page, or nil when the store is not the local writable one
  /// or the supplied project is not a local project.
  @discardableResult
  func createPage(projectID: UUID? = nil) -> MemoraDocument? {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return nil }
    if let projectID, space(id: projectID) == nil { return nil }
    let page = MemoraDocument(
      title: String(localized: "新しいページ"),
      kind: .document,
      markdown: "",
      spaceID: projectID,
      isPage: true
    )
    return addDocument(page) ? page : nil
  }

  /// Replaces a document's title and body. The body is markdown for a written
  /// document and the slide outline for slides.
  ///
  /// `removingDraft` lets a page commit its text and discard the matching safety
  /// copy in the same SQLite transaction, so a saved page cannot restore an
  /// older draft after a restart. Other callers keep the old behavior.
  @discardableResult
  func updateDocument(_ id: UUID, title: String, body: String, expectedUpdatedAt: Date? = nil,
                      removingDraft draftKey: String? = nil) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), let index = documents.firstIndex(where: { $0.id == id }),
          expectedUpdatedAt.map({ $0 == documents[index].updatedAt }) ?? true,
          let edited = documents[index].editing(title: title, body: body) else { return false }
    let removals = draftKey.map { [DraftStore.storageKey(for: $0)] } ?? []
    guard edited != documents[index] else {
      guard !removals.isEmpty else { return true }
      return persistBatch({ [] }, removing: removals)
    }
    var candidate = documents
    candidate[index] = edited
    guard persistBatch({ [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] },
                       removing: removals) else { return false }
    documents = candidate
    return true
  }

  /// Saves the version a page editing session replaced. The page text itself is
  /// already stored; this only appends the earlier snapshot to its history.
  @discardableResult
  func checkpointPage(_ id: UUID, revision: DocumentPageRevision) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    var candidate = documents
    candidate[index].recordPageRevision(revision)
    guard candidate[index] != documents[index] else { return true }
    guard persistNow(candidate, forKey: StorageKey.documents) else { return false }
    documents = candidate
    return true
  }

  /// Puts an earlier page version back. The version being replaced is kept in
  /// the history, and reading drafts for the page are discarded so they cannot
  /// restore the replaced text over the chosen one.
  @discardableResult
  func restorePageRevision(_ documentID: UUID, revisionID: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = documents.firstIndex(where: { $0.id == documentID }),
          let revision = documents[index].pageRevisions?.first(where: { $0.id == revisionID }) else { return false }
    var candidate = documents
    candidate[index].recordPageRevision(DocumentPageRevision(
      title: candidate[index].title,
      markdown: candidate[index].markdown,
      savedAt: candidate[index].updatedAt))
    guard let restored = candidate[index].editing(title: revision.title, body: revision.markdown) else { return false }
    candidate[index] = restored
    guard persistNow(candidate, forKey: StorageKey.documents) else { return false }
    documents = candidate
    DraftStore.clear("editor.\(currentTeamID ?? "personal").page.\(documentID)")
    DraftStore.clear("document.\(documentID).body")
    return true
  }

  /// Files a page under another local workspace, or under none. The page keeps
  /// its identity, body, drafts and generated provenance; only its workspace
  /// membership changes.
  @discardableResult
  func moveDocument(_ id: UUID, to spaceID: UUID?) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          spaceID.map({ space(id: $0) != nil }) ?? true,
          let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    var moved = documents[index]
    moved.spaceID = spaceID
    moved.additionalSpaceIDs = nil
    if spaceID == nil, moved.isProjectOnlyInLibrary {
      moved.libraryVisibility = .visible
    }
    guard moved != documents[index] else { return true }
    let previous = documents[index]
    moved.updatedAt = .now
    var candidate = documents
    candidate[index] = moved
    let stored = persistBatch { [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] }
    guard stored else { return false }
    documents = candidate
    invalidateProjectEvidence([.document(id)])
    scheduleUndo(UndoAction(message: "「\(moved.displayTitle)」を移動しました") { [weak self] in
      guard let self, let current = self.documents.firstIndex(where: { $0.id == id }) else { return false }
      var restored = self.documents
      restored[current].spaceID = previous.spaceID
      restored[current].additionalSpaceIDs = previous.additionalSpaceIDs
      restored[current].libraryVisibility = previous.libraryVisibility
      restored[current].updatedAt = .now
      guard self.persistNow(restored, forKey: StorageKey.documents) else { return false }
      self.documents = restored
      self.invalidateProjectEvidence([.document(id)])
      return true
    } finalize: {})
    return true
  }

  @discardableResult
  func deleteDocument(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable() else { return false }
    guard let index = documents.firstIndex(where: { $0.id == id }) else { return false }
    let document = documents[index]
    let candidate = documents.filter { $0.id != id }
    guard persistNow(candidate, forKey: StorageKey.documents) else { return false }
    documents = candidate
    // A draft someone threw away is not written again for the same step.
    if let origin = document.draftOrigin { TaskDraftPreferences.decline(origin.taskID) }
    invalidateProjectEvidence([.document(id)])
    let workspace = currentTeamID, generation = aiWorkspaceGeneration
    scheduleUndo(UndoAction(message: "「\(document.displayTitle)」を削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, self.isStoreWritable(),
            !self.documents.contains(where: { $0.id == id }) else { return false }
      var restored = self.documents
      restored.insert(document, at: min(index, restored.count))
      guard self.persistNow(restored, forKey: StorageKey.documents) else { return false }
      self.documents = restored
      self.invalidateProjectEvidence([.document(id)])
      return true
    } finalize: { [weak self] in
      guard let self else { return }
      Task { @MainActor in
        guard workspace == self.currentTeamID, generation == self.aiWorkspaceGeneration else { return }
        let retained = Set(self.documents.flatMap(\.artifactFileReferences) + self.companyTemplates.map(\.fileReference) + self.projectSources.flatMap(\.fileReferences))
        await ProjectSourceFiles.shared.remove(document.artifactFileReferences.filter { !retained.contains($0) })
      }
    })
    return true
  }

  @discardableResult
  func updateDocumentSlides(_ id: UUID, title: String, slides: [DocumentSlide], expectedUpdatedAt: Date,
                            plan: PresentationPlan? = nil) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(), let index = documents.firstIndex(where: { $0.id == id }),
          documents[index].updatedAt == expectedUpdatedAt, documents[index].kind == .slides,
          documents[index].hasValidRevisions, (documents[index].contentRevision ?? 0) < Int.max,
          !slides.isEmpty, slides.count <= 65, Set(slides.map(\.id)).count == slides.count else { return false }
    var edited = documents[index]
    edited.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
    edited.slides = slides
    edited.presentationPlan = (plan ?? edited.presentationPlan)?.reconciled(with: slides)
    guard edited.presentationPlan?.isValid(for: slides) ?? true else { return false }
    guard edited != documents[index] else { return true }
    edited.contentRevision = (edited.contentRevision ?? 0) + 1
    edited.updatedAt = .now
    var candidate = documents; candidate[index] = edited
    guard persistBatch({ [(key: StorageKey.documents, data: try RecordStore.encoded(candidate))] }) else { return false }
    documents = candidate
    invalidateProjectEvidence([.document(id)])
    return true
  }
}
