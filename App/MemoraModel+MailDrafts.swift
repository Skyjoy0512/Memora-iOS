import Foundation

extension MemoraModel {
  @discardableResult
  func saveMailDraft(_ draft: MailDraft) -> Bool {
    guard !isRestoring, draft.workspaceID == currentTeamID, draft.body.count <= 100_000,
          draft.subject.count <= 500, draft.recipients.count + draft.cc.count + draft.bcc.count <= 100,
          (draft.recipients + draft.cc + draft.bcc).allSatisfy(MailDraft.validAddress),
          draft.provenance?.isValid ?? true,
          draft.provenance.map({ $0.workspaceID == draft.workspaceID }) ?? true, isStoreWritable() else { return false }
    var candidate = mailDrafts
    if let index = candidate.firstIndex(where: { $0.id == draft.id }) { candidate[index] = draft }
    else { guard candidate.count < 1_000 else { return false }; candidate.insert(draft, at: 0) }
    guard persistNow(candidate, forKey: "memora.mailDrafts.v1") else { return false }
    mailDrafts = candidate
    return true
  }

  @discardableResult
  func deleteMailDraft(_ id: UUID) -> Bool {
    guard !isRestoring, let index = mailDrafts.firstIndex(where: { $0.id == id && $0.workspaceID == currentTeamID }) else {
      return false
    }
    let removed = mailDrafts[index]
    var candidate = mailDrafts
    candidate.remove(at: index)
    guard persistNow(candidate, forKey: "memora.mailDrafts.v1") else { return false }
    mailDrafts = candidate
    for field in ["body", "subject", "to", "cc", "bcc"] { DraftStore.clear("mail.\(id).\(field)") }
    let title = removed.subject.isEmpty ? "件名なし" : removed.subject
    scheduleUndo(UndoAction(message: "下書き「\(title)」を削除しました") { [weak self] in
      self?.restoreMailDraft(removed, at: index) ?? false
    } finalize: {})
    return true
  }

  /// Puts a deleted draft back in its old position, again only after the write.
  private func restoreMailDraft(_ draft: MailDraft, at index: Int) -> Bool {
    guard !isRestoring, draft.workspaceID == currentTeamID, isStoreWritable() else { return false }
    if mailDrafts.contains(where: { $0.id == draft.id }) { return true }
    var candidate = mailDrafts
    candidate.insert(draft, at: min(max(0, index), candidate.count))
    guard persistNow(candidate, forKey: "memora.mailDrafts.v1") else { return false }
    mailDrafts = candidate
    return true
  }
}
