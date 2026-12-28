import Foundation

extension MemoraModel {
  var skillCatalog: [MemoraSkill] { MemoraSkill.bundled + customSkills }

  /// Stage a selection for review; opening a skill never sends a question.
  func prepareSkillInComposer(_ id: String) {
    guard let skill = skillCatalog.first(where: { $0.id == id }),
          !disabledSkillIDs.contains(id) else { return }
    appendComposerMention(pluginID: "skill:" + id, label: skill.name)
    isToolsPresented = false
    isSettingsPresented = false
    isSearchActive = false
    selectedTab = .askAI
    composerFocusRequest = UUID()
  }

  func saveCustomSkill(_ skill: MemoraSkill) -> Bool {
    let knownTools = Set(AgentTool.allCases.map(\.rawValue))
    guard !isRestoring, MemoraSkillMarkdown.valid(skill), skill.toolNames.allSatisfy(knownTools.contains) else { return false }
    var candidate = customSkills
    if let index = candidate.firstIndex(where: { $0.id == skill.id }) { candidate[index] = skill }
    else { guard candidate.count < 30 else { return false }; candidate.append(skill) }
    guard persistNow(candidate, forKey: StorageKey.customSkills) else { return false }
    customSkills = candidate
    return true
  }

  func deleteCustomSkill(_ id: String) -> Bool {
    guard let index = customSkills.firstIndex(where: { $0.id == id }), !isRestoring else { return false }
    let removed = customSkills[index]
    let wasDisabled = disabledSkillIDs.contains(id)
    let candidate = customSkills.filter { $0.id != id }
    guard persistNow(candidate, forKey: StorageKey.customSkills) else { return false }
    customSkills = candidate
    disabledSkillIDs.removeAll { $0 == id }
    scheduleUndo(UndoAction(message: "「\(removed.name)」を削除しました") { [weak self] in
      guard let self, !self.isRestoring, !self.customSkills.contains(where: { $0.id == id }) else { return false }
      var restored = self.customSkills
      restored.insert(removed, at: min(index, restored.count))
      guard self.persistNow(restored, forKey: StorageKey.customSkills) else { return false }
      self.customSkills = restored
      if wasDisabled, !self.disabledSkillIDs.contains(id) { self.disabledSkillIDs.append(id) }
      return true
    } finalize: {})
    return true
  }

  func recordSkillSelection(_ ids: [String]) {
    guard !ids.isEmpty else { return }
    let validIDs = Set(skillCatalog.map(\.id))
    var candidate = skillLastSelectedAt.filter { validIDs.contains($0.key) }
    for id in ids where validIDs.contains(id) { candidate[id] = .now }
    let history = candidate.map { SkillSelection(skillID: $0.key, selectedAt: $0.value) }
    guard persistNow(history, forKey: StorageKey.skillUsage) else { return }
    skillLastSelectedAt = candidate
  }
}
