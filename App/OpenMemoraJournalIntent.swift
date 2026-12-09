import AppIntents

struct OpenMemoraJournalIntent: AppIntent {
  static var title: LocalizedStringResource = "Memoraの保管したジャーナルを開く"
  static var openAppWhenRun = true
  @Dependency private var model: MemoraModel

  @MainActor func perform() async throws -> some IntentResult {
    // The journal is no longer a main destination. An existing shortcut or a
    // saved link still opens its stored entries rather than failing.
    model.openSystemDestination(.journal)
    return .result()
  }
}
