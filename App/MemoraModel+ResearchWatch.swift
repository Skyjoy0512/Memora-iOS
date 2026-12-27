import Foundation

extension MemoraModel {
  /// Adds a topic to watch. The topic is the only thing sent to the search API,
  /// and only when the person taps the check button.
  @discardableResult
  func addResearchWatch(topic: String, projectID: UUID? = nil) -> UUID? {
    guard !isRestoring, currentTeamID == nil, !isStoreProtected,
          let validated = try? WebResearchClient.validate(topic) else { return nil }
    let watch = ResearchWatch(topic: validated, projectID: projectID)
    guard watch.isValid,
          !researchWatches.contains(where: {
            $0.topic == validated && $0.projectID == projectID
          }) else { return nil }
    researchWatches.append(watch)
    return watch.id
  }

  func removeResearchWatch(_ id: UUID) {
    guard let index = researchWatches.firstIndex(where: { $0.id == id }) else { return }
    let removed = researchWatches.remove(at: index)
    scheduleUndo(UndoAction(message: "「\(removed.topic)」を調査テーマから削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, !self.isStoreProtected else { return false }
      if self.researchWatches.contains(where: { $0.id == removed.id }) { return true }
      self.researchWatches.insert(removed, at: min(max(0, index), self.researchWatches.count))
      return true
    } finalize: {})
  }

  /// One explicit search for one watch. No result is fetched on a schedule, and
  /// a failure leaves the previous entries untouched so a temporary network
  /// error does not look like every source disappeared.
  func checkResearchWatch(_ id: UUID) async -> ResearchWatchDiff? {
    guard !isRestoring, currentTeamID == nil, !isStoreProtected,
          let watch = researchWatches.first(where: { $0.id == id }),
          let key = KeychainStore.string(forKey: WebResearchClient.keyName),
          !key.isEmpty else { return nil }
    do {
      let sources = try await WebResearchClient.search(query: watch.topic,
                                                       mode: .search, key: key)
      guard currentTeamID == nil, !isRestoring,
            let index = researchWatches.firstIndex(where: { $0.id == id }) else {
        return nil
      }
      var entries: [ResearchWatchEntry] = []
      var seen: Set<String> = []
      for source in sources {
        let url = source.url.absoluteString
        guard seen.insert(url).inserted else { continue }
        entries.append(ResearchWatchEntry(
          url: url, title: String(source.title.prefix(200)),
          publishedAt: source.publishedAt))
        if entries.count >= ResearchWatch.maximumEntries { break }
      }
      let diff = ResearchWatchDiffBuilder.diff(
        previous: researchWatches[index].lastEntries, current: entries)
      researchWatches[index].lastEntries = entries
      researchWatches[index].lastCheckedAt = .now
      return diff
    } catch {
      return nil
    }
  }
}
