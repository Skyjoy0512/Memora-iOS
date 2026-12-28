import Foundation

extension MemoraModel {
  /// Templates offered when choosing one: the person's own first, then those
  /// added from the marketplace, in catalog order.
  var installedMarketTemplates: [SummaryMarketTemplate] {
    customTemplates + SummaryTemplateCatalog.market.filter { installedTemplateIDs.contains($0.id) }
  }

  func installTemplate(_ id: String) {
    guard !installedTemplateIDs.contains(id) else { return }
    installedTemplateIDs.append(id)
    persistInstalledTemplates()
  }

  func uninstallTemplate(_ id: String) {
    installedTemplateIDs.removeAll { $0 == id }
    persistInstalledTemplates()
    if defaultTemplateID == id { defaultTemplateID = nil }
  }

  func isTemplateAvailable(_ id: String) -> Bool {
    installedTemplateIDs.contains(id) || customTemplates.contains { $0.id == id }
  }

  // MARK: - The person's own templates

  /// Adds or updates one of the person's templates.
  @discardableResult
  func saveCustomTemplate(_ template: SummaryMarketTemplate) -> Bool {
    guard !isRestoring, isStoreWritable() else { return false }
    var template = template
    template.isCustom = true
    template.lead = template.title
    var candidate = customTemplates
    if let index = candidate.firstIndex(where: { $0.id == template.id }) {
      candidate[index] = template
    } else {
      candidate.append(template)
    }
    guard persistNow(candidate, forKey: StorageKey.customTemplates) else { return false }
    customTemplates = candidate
    return true
  }

  func deleteCustomTemplate(_ id: String) {
    guard let index = customTemplates.firstIndex(where: { $0.id == id }) else { return }
    let removed = customTemplates[index]
    let wasDefault = defaultTemplateID == id
    var candidate = customTemplates
    candidate.remove(at: index)
    guard persistNow(candidate, forKey: StorageKey.customTemplates) else { return }
    customTemplates = candidate
    if wasDefault { defaultTemplateID = nil }
    scheduleUndo(UndoAction(message: "「\(removed.title)」を削除しました") { [weak self] in
      guard let self, !self.customTemplates.contains(where: { $0.id == id }) else { return false }
      var restored = self.customTemplates
      restored.insert(removed, at: min(index, restored.count))
      guard self.persistNow(restored, forKey: StorageKey.customTemplates) else { return false }
      self.customTemplates = restored
      if wasDefault { self.defaultTemplateID = id }
      return true
    } finalize: {})
  }

  // MARK: - Default

  var defaultSummaryChoice: SummaryTemplateChoice {
    let id = SummaryTemplateSelector.preferredTemplateID(explicitID: defaultTemplateID,
      recommendedIDs: OccupationCatalog.recommendedIDs(for: occupationProfile),
      availableIDs: Set(allSummaryChoices.map(\.id)), fallbackID: SummaryTemplateChoice.standard.id)
    return summaryChoice(id) ?? .standard
  }

  var followsOccupationSummaryTemplates: Bool { defaultTemplateID == nil }

  func useOccupationSummaryTemplates() {
    defaultTemplateID = nil
    summaryPreferences.method = .automatic
  }

  func setDefaultSummaryTemplate(_ id: String) {
    guard summaryChoice(id) != nil else { return }
    defaultTemplateID = id
    summaryPreferences.method = .fixed
  }

  private func persistInstalledTemplates() {
    UserDefaults.standard.set(installedTemplateIDs, forKey: StorageKey.installedTemplates)
  }
}
