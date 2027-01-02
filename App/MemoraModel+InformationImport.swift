import Foundation

extension MemoraModel {
  @discardableResult
  func importInformationFile(_ url: URL, context: LocalImportContext?) async -> UUID? {
    guard let context, context.isCurrent(in: self), !isImporting else { return nil }
    isImporting = true
    importErrorMessage = nil
    defer {
      isImporting = false
      Task { await processPendingWatchAudioImports() }
    }
    do {
      guard let ids = try await importInformationSources(url, context: context), let id = ids.first else {
        importErrorMessage = persistenceFailureMessage ?? "資料を保存できませんでした。もう一度追加してください。"
        return nil
      }
      guard context.isCurrent(in: self) else { return nil }
      InteractionFeedback.shared.send(.success)
      // Registering information does not open it: the person stays on the
      // screen where the file or link was added, and extraction continues in
      // the background.
      return id
    } catch { importErrorMessage = error.memoraUserMessage; return nil }
  }
}
