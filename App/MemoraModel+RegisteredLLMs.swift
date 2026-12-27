import Foundation

extension MemoraModel {
  /// Deletes one registered model with an undo offer. The API key and
  /// conversations are not part of this registration and stay untouched.
  @discardableResult
  func deleteRegisteredLLM(_ id: UUID) -> Bool {
    guard let index = registeredLLMs.models.firstIndex(where: { $0.id == id }) else { return false }
    let removed = registeredLLMs.models[index]
    let wasSelected = registeredLLMs.selectedID == id
    registeredLLMs.remove(id)
    scheduleUndo(UndoAction(message: "「\(removed.name)」を登録から削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, !self.isStoreProtected else { return false }
      return self.registeredLLMs.restore(removed, at: index, selected: wasSelected)
    } finalize: {})
    return true
  }
}
