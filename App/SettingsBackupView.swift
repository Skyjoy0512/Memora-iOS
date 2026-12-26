import SwiftUI
import UniformTypeIdentifiers

/// Exports the records and their media as a versioned package, and restores one
/// when this device has nothing to lose.
struct SettingsBackupView: View {
  @Environment(MemoraModel.self) private var model
  @State private var activeWork: BackupWork?
  @State private var isImporterPresented = false
  @State private var shareItems: [Any] = []
  @State private var isSharing = false
  @State private var temporaryBackupURL: URL?
  @State private var errorMessage: String?
  @State private var statusMessage: String?
  @State private var shareRecordsBackup = false
  @State private var isWeeklyFolderExplanationPresented = false
  @State private var isWeeklyFolderPickerPresented = false
  @State private var isWeeklyExporting = false
  @AppStorage(BackupPreferences.lastExportedAtKey) private var lastExportedAt = 0.0
  @AppStorage(BackupPreferences.weeklyEnabledKey) private var weeklyEnabled = false
  @AppStorage(BackupPreferences.weeklyFolderNameKey) private var weeklyFolderName = ""
  @AppStorage(BackupPreferences.lastAutoExportErrorKey) private var lastAutoExportError = ""
  @AccessibilityFocusState private var isProgressFocused: Bool

  private enum BackupWork {
    case exporting
    case restoring

    var label: String {
      switch self {
      case .exporting: "書き出しています…"
      case .restoring: "復元しています…"
      }
    }
  }

  private var isWorking: Bool {
    activeWork != nil
  }

  var body: some View {
    MemoraForm {
      if lastExportedAt == 0 {
        Section {
          MemoraSetupHeader(illustration: .jar, title: "バックアップ",
                            message: "記録と音声をこのiPhoneの外にも書き出せます。")
            .listRowBackground(Color.clear)
        }
      }
      Section {
        Text("最後のバックアップ: \(BackupPreferences.ageText(since: lastExportedAt > 0 ? Date(timeIntervalSince1970: lastExportedAt) : nil))")
          .font(.subheadline)
          .foregroundStyle(.secondary)
      } header: {
        SettingsSectionTitle("バックアップの状態")
      }

      Section {
        Toggle("毎週自動で書き出す", isOn: Binding(
          get: { weeklyEnabled && !weeklyFolderName.isEmpty },
          set: { enabled in
            if enabled {
              isWeeklyFolderExplanationPresented = true
            } else {
              weeklyEnabled = false
              WeeklyBackupService.disable()
            }
          }
        ))
        Button(weeklyFolderName.isEmpty ? "書き出し先のフォルダを選ぶ" : "書き出し先: \(weeklyFolderName)") {
          isWeeklyFolderExplanationPresented = true
        }
        .disabled(isWorking || isWeeklyExporting || model.isStoreProtected)
        if isWeeklyExporting {
          MemoraLoadingLabel(label: "書き出しています…")
        }
        if !lastAutoExportError.isEmpty {
          Text("前回の自動バックアップ: \(lastAutoExportError)")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      } header: {
        SettingsSectionTitle("毎週の自動バックアップ")
      } footer: {
        Text("書き出し先にiCloud Driveなど端末の外のフォルダを選んだ場合、バックアップはこのiPhoneの外へ書き出されます。自動バックアップは最新3件だけを残し、それ以前の自動バックアップは選んだフォルダから削除します。")
      }

      if model.isStoreProtected {
        if model.currentTeamID == nil {
          Section {
            Button("読み取れた記録を書き出す", icon: .squareAndArrowUp) {
              export(recoveringArchive: true)
            }
            .disabled(isWorking)
            .accessibilityIdentifier("backup.archive.recover")
          } header: {
            SettingsSectionTitle("保護された保存データ")
          } footer: {
            Text("読み取れた記録だけを含みます。書き出したバックアップは、記録が空のMemoraにだけ復元できます。")
          }
        }
      } else {
        Section {
          SettingsValue(title: "会議", value: "\(model.meetings.count)件", icon: .docText)
          SettingsValue(title: "フォルダ", value: "\(model.spaces.count)件", icon: .folder)
          SettingsValue(title: "タスク", value: "\(model.tasks.count)件", icon: .checklist)
          SettingsValue(title: "ジャーナル", value: "\(model.lifeLogEntries.count)件", icon: .calendar)
          SettingsValue(title: "人", value: "\(model.people.count)件", icon: .person2)
          SettingsValue(title: "AIの記憶", value: "\(model.aiMemories.count)件", icon: .brainHeadProfile)
          SettingsValue(title: "AI履歴", value: "\(model.aiHistory.count)件", icon: .chatBubble)
          SettingsValue(title: "成果物", value: "\(model.documents.count)件", icon: .docText)
          SettingsValue(title: "音声と写真", value: "媒体として同梱", icon: .photo)
        } header: {
          SettingsSectionTitle("含まれるもの")
        } footer: {
          Text("フォルダの添付・チャット、調査結果、メール下書き、会社テンプレート、自作スキルと選択状態も含みます。APIキーや設定、自作の要約テンプレート、自分の声のサンプルは含みません。")
        }
      }

      Section {
        Button("バックアップを書き出す", icon: .squareAndArrowUp) {
          export()
        }
        .disabled(isWorking || model.isStoreProtected)

        Button("バックアップから復元", icon: .squareAndArrowDown) {
          isImporterPresented = true
        }
        .disabled(isWorking || model.isStoreProtected || !model.isEmpty)
      } header: {
        SettingsSectionTitle("バックアップ")
      } footer: {
        Text(model.isStoreProtected
             ? "保存データを保護している間は、通常のバックアップと復元は行えません。"
             : (model.isEmpty
                ? "復元できるのは、このiPhoneの記録が空のときだけです。"
                : "このiPhoneに記録があるため復元できません。既存の記録を上書きしないためです。"))
      }
    }
    .navigationTitle("バックアップ")
    .memoraBackButton()
    .task(id: weeklyEnabled) {
      guard weeklyEnabled else { return }
      isWeeklyExporting = true
      _ = await WeeklyBackupService.exportIfDue(model: model)
      isWeeklyExporting = false
      lastExportedAt = UserDefaults.standard.double(forKey: BackupPreferences.lastExportedAtKey)
      lastAutoExportError = UserDefaults.standard.string(forKey: BackupPreferences.lastAutoExportErrorKey) ?? ""
    }
    .accessibilityHidden(isWorking)
    .overlay {
      if let activeWork {
        workingOverlay(activeWork.label)
      }
    }
    .fileImporter(isPresented: $isImporterPresented, allowedContentTypes: [.folder]) { result in
      restore(result)
    }
    .confirmationDialog("書き出し先を選びます", isPresented: $isWeeklyFolderExplanationPresented, titleVisibility: .visible) {
      Button("フォルダを選ぶ") { isWeeklyFolderPickerPresented = true }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("選んだフォルダがiCloud Driveなど端末の外にある場合、バックアップは端末の外へ書き出されます。最新3件だけを残します。")
    }
    .fileImporter(isPresented: $isWeeklyFolderPickerPresented, allowedContentTypes: [.folder]) { result in
      chooseWeeklyFolder(result)
    }
    .sheet(isPresented: $isSharing, onDismiss: cleanUpTemporaryBackup) {
      ActivityView(items: shareItems, onComplete: { completed in
        cleanUpTemporaryBackup()
        recordCompletedShare(completed)
      })
    }
    .alert("バックアップ", isPresented: errorPresented) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(errorMessage ?? "")
    }
    .alert("バックアップ", isPresented: statusPresented) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(statusMessage ?? "")
    }
  }

  private func workingOverlay(_ label: String) -> some View {
    VStack(spacing: 12) {
      MemoraSpinner()
      Text(label)
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    .padding(MemoraSpacing.card)
    .memoraCard()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.ultraThinMaterial)
    .allowsHitTesting(true)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityAddTraits(.isModal)
    .accessibilityFocused($isProgressFocused)
    .onAppear { isProgressFocused = true }
  }

  private func export(recoveringArchive: Bool = false) {
    guard !isWorking else { return }
    statusMessage = nil
    activeWork = .exporting
    Task {
      defer { activeWork = nil }
      do {
        let url: URL
        if recoveringArchive {
          // Only verified rows are read; the protected store itself is untouched.
          url = try await model.makeArchiveRecoveryPackage()
        } else {
          // The package is written, media and manifest together, before anything
          // says it succeeded. The temp folder is cleaned up after sharing.
          url = try await model.makeBackupPackage()
        }
        shareRecordsBackup = !recoveringArchive
        temporaryBackupURL = url
        shareItems = [url]
        isSharing = true
      } catch {
        errorMessage = message(for: error)
      }
    }
  }

  private func restore(_ result: Result<URL, any Error>) {
    guard case .success(let url) = result else {
      // Choosing nothing is not a failure worth an alert.
      if case .failure(let error) = result, isCancellation(error) { return }
      errorMessage = "フォルダを選択できませんでした。"
      return
    }
    guard !isWorking else { return }

    statusMessage = nil
    activeWork = .restoring
    let accessed = url.startAccessingSecurityScopedResource()
    Task {
      defer {
        if accessed { url.stopAccessingSecurityScopedResource() }
        activeWork = nil
      }
      do {
        try await model.restoreBackup(from: url)
        // Only after the media is in place and the records are stored.
        statusMessage = "バックアップから復元しました。"
      } catch {
        errorMessage = message(for: error)
      }
    }
  }

  private func chooseWeeklyFolder(_ result: Result<URL, any Error>) {
    switch result {
    case .failure(let error):
      if !isCancellation(error) { errorMessage = "書き出し先のフォルダを選択できませんでした。" }
    case .success(let url):
      do {
        try WeeklyBackupService.saveBookmark(for: url)
        weeklyEnabled = true
        weeklyFolderName = url.lastPathComponent
        lastAutoExportError = ""
        statusMessage = "毎週の自動バックアップの書き出し先を設定しました。"
        isWeeklyExporting = true
        Task {
          let done = await WeeklyBackupService.exportIfDue(model: model, force: false)
          isWeeklyExporting = false
          lastExportedAt = UserDefaults.standard.double(forKey: BackupPreferences.lastExportedAtKey)
          lastAutoExportError = UserDefaults.standard.string(forKey: BackupPreferences.lastAutoExportErrorKey) ?? ""
          if done {
            WeeklyBackupService.scheduleNext()
          } else if !lastAutoExportError.isEmpty {
            errorMessage = "自動バックアップを書き出せませんでした：\(lastAutoExportError)"
          }
        }
      } catch {
        weeklyEnabled = false
        errorMessage = "このフォルダを書き出し先に保存できませんでした。別のフォルダを選んでください。"
      }
    }
  }

  /// A backup counts only after the share sheet reports a completed share;
  /// cancelling the sheet must not update the age or hide Home's reminder.
  private func recordCompletedShare(_ completed: Bool) {
    defer { shareRecordsBackup = false }
    guard BackupShareResult.shouldRecord(completed: completed, isBackup: shareRecordsBackup) else { return }
    let now = Date.now
    BackupPreferences.recordLastBackup(at: now)
    lastExportedAt = now.timeIntervalSince1970
  }

  /// Removes the temporary package once the share sheet is done with it, never
  /// while it is still being shared.
  private func cleanUpTemporaryBackup() {
    guard let url = temporaryBackupURL else { return }
    temporaryBackupURL = nil
    shareItems = []
    try? FileManager.default.removeItem(at: url)
  }

  /// The real reason a backup failed, including a full disk, rather than one
  /// message for every cause.
  private func message(for error: any Error) -> String {
    if let recovery = error as? MemoraModel.ArchiveRecoveryError {
      return recovery.message
    }
    if let backup = error as? BackupPackage.BackupError,
       let description = backup.errorDescription {
      return description
    }
    let nsError = error as NSError
    if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileWriteOutOfSpaceError {
      return "空き容量が足りません。不要なデータを削除してお試しください。"
    }
    return error.localizedDescription
  }

  private func isCancellation(_ error: any Error) -> Bool {
    let nsError = error as NSError
    return nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError
  }

  private var errorPresented: Binding<Bool> {
    Binding {
      errorMessage != nil
    } set: { isPresented in
      if !isPresented { errorMessage = nil }
    }
  }

  private var statusPresented: Binding<Bool> {
    Binding {
      statusMessage != nil
    } set: { isPresented in
      if !isPresented { statusMessage = nil }
    }
  }
}
