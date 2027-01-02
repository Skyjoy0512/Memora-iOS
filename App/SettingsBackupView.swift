import SwiftUI
import UniformTypeIdentifiers

/// Capacity, old audio removal, backups and recently deleted records.
struct SettingsBackupView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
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
  @State private var isBulkDeletePresented = false
  @State private var isExportOptionsPresented = false
  @State private var exportRecoveryRequested = false
  @State private var pendingExportRequested = false
  @State private var pendingExportPassword: String?
  @State private var pendingRestoreURL: URL?
  @State private var pendingRestoreAccessed = false
  @State private var pendingRestoreSuccess = false
  @State private var isRestorePasswordPresented = false
  @State private var isWeeklyPasswordPresented = false
  @State private var weeklyPasswordConfigured = false
  @State private var weeklyPasswordUnreadable = false
  @State private var weeklyPasswordNeedsReset = false
  @State private var breakdown = StorageUsage.Breakdown(audio: 0, photos: 0, other: 0)
  @AppStorage(BackupPreferences.lastExportedAtKey) private var lastExportedAt = 0.0
  @AppStorage(BackupPreferences.weeklyEnabledKey) private var weeklyEnabled = false
  @AppStorage(BackupPreferences.weeklyFolderNameKey) private var weeklyFolderName = ""
  @AppStorage(BackupPreferences.lastAutoExportErrorKey) private var lastAutoExportError = ""
  @AccessibilityFocusState private var isProgressFocused: Bool
  @State private var oldAudio: (count: Int, bytes: Int64)?
  #if DEBUG
  @State private var didRestoreDebugFixture = false
  #endif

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

  private var backupTitle: String {
    guard lastExportedAt > 0 else { return "まだ書き出していません" }
    let last = Date(timeIntervalSince1970: lastExportedAt)
    if Calendar.current.isDateInToday(last) { return "今日、書き出しました" }
    return "\(BackupPreferences.ageText(since: last))に書き出しました"
  }

  var body: some View {
    let old = oldAudio
    MemoraForm {
      if !model.isStoreProtected {
        Section {
          MemoraTonePanel(tone: .suna, illustration: .jar, title: LocalizedStringKey(backupTitle),
                          message: "記録と音声を、iPhoneの外にも残せます。", minHeight: 230) {
            Button("書き出す") { export() }
              .buttonStyle(MemoraButtonStyle(height: 44))
              .disabled(isWorking)
              .accessibilityLabel("今すぐ書き出す")
          }
          .listRowSeparator(.hidden)
          .memoraEnter()
          .listRowBackground(MemoraToneFill(tone: .suna))
        }
      }

      Section {
        usageCard
      }

      Section {
        Button {
          isBulkDeletePresented = true
        } label: {
          MemoraMenuRowContent {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("90日より前の音声を消す")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text(oldAudioDescription)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(old == nil || old?.count == 0)
        .memoraEnter()
      }

      Section {
        LabeledContent {
          Text(BackupPreferences.ageText(since: lastExportedAt > 0 ? Date(timeIntervalSince1970: lastExportedAt) : nil))
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
        } label: {
          Text("最後のバックアップ")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)

        Toggle(isOn: Binding(
          get: { weeklyEnabled && !weeklyFolderName.isEmpty },
          set: { enabled in
            if enabled {
              isWeeklyFolderExplanationPresented = true
            } else {
              weeklyEnabled = false
              WeeklyBackupService.disable()
            }
          }
        )) {
          Text("毎週、自動で書き出す")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .tint(MemoraPalette.switchOn)
        .frame(minHeight: MemoraSpacing.touchTarget)

        Button {
          isWeeklyFolderExplanationPresented = true
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            let value = isWeeklyExporting ? "書き出しています…" : (weeklyFolderName.isEmpty ? "未設定" : weeklyFolderName)
            if typeSize.isAccessibilitySize {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text("書き出す先")
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(value)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            } else {
              Text("書き出す先")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text(value)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(1)
            }
            MemoraDisclosureArrow()
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(isWorking || isWeeklyExporting || model.isStoreProtected)

        Button {
          isWeeklyPasswordPresented = true
        } label: {
          SettingsValue(title: "自動バックアップのパスワード",
            value: weeklyPasswordUnreadable ? "確認できません"
              : (weeklyPasswordNeedsReset ? "パスワードを設定し直してください"
                : (weeklyPasswordConfigured ? "設定済み" : "暗号化されていません")),
            icon: .lock)
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(isWorking || isWeeklyExporting || model.isStoreProtected)
      } header: {
        MemoraFormHeader {
          Text("バックアップ")
        }
      } footer: {
        MemoraFormFooter {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            if !lastAutoExportError.isEmpty {
              Text("前回の自動バックアップ: \(lastAutoExportError)")
            }
            if weeklyPasswordUnreadable {
              Text("パスワードを読み取れませんでした。暗号化されていないバックアップには切り替えません。ロックを解除してから、もう一度お試しください。")
            } else if weeklyPasswordNeedsReset {
              Text("自動バックアップのパスワードが見つかりません。パスワードを設定し直してください。暗号化されていないバックアップには切り替えません。")
            } else if weeklyPasswordConfigured {
              Text("自動バックアップはパスワードで暗号化されます。パスワードを変えても、以前のバックアップには変更前のパスワードが必要です。")
            } else {
              Text("自動バックアップは暗号化されていません。パスワードを設定すると暗号化して書き出します。設定するには上の行を押してください。")
            }
            Text("以前のバックアップや別のiPhoneのバックアップは、自動では消しません。")
          }
        }
      }

      Section {
        Button {
          isImporterPresented = true
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .arrowCounterclockwise, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("バックアップから戻す")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("記録が空の時だけできます")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            Spacer(minLength: MemoraSpacing.sm)
            MemoraDisclosureArrow()
          }
          .memoraFormRow()
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .disabled(isWorking || model.isStoreProtected || !model.isEmpty)
        .accessibilityHint(model.isStoreProtected
                           ? "保存データを保護している間は、通常のバックアップと復元は行えません。"
                           : (model.isEmpty ? "" : "このiPhoneに記録があるため復元できません。既存の記録を上書きしないためです。"))
        .memoraEnter()

        MemoraMenuLink(dividerLeadingInset: 0) {
          RecentlyDeletedView()
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .trash, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("最近削除した項目")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text("\((model.trashedRecords.count + model.trashedLifeLogEntries.count))件")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        .memoraEnter()
      }

      if model.isStoreProtected, model.currentTeamID == nil {
        Section {
          Button("読み取れた記録を書き出す", icon: .squareAndArrowUp) {
            export(recoveringArchive: true)
          }
          .disabled(isWorking)
          .accessibilityIdentifier("backup.archive.recover")
        } header: {
          MemoraFormHeader {
            Text("保護された保存データ")
          }
        } footer: {
          MemoraFormFooter {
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
          MemoraFormHeader {
            Text("含まれるもの")
          }
        } footer: {
          MemoraFormFooter {
          Text("フォルダの添付・チャット、調査結果、メール下書き、会社テンプレート、自作スキルと選択状態も含みます。APIキーや設定、自作の要約テンプレート、自分の声のサンプルは含みません。")

          }
        }
      }

      Section {
        MemoraMenuLink(dividerLeadingInset: 0) {
          StorageUsageView()
        } label: {
          Text("記録ごとの音声を削除")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        MemoraMenuLink(dividerLeadingInset: 0) {
          ComposerDraftRecoveryView()
        } label: {
          Text("Ask AIの下書き")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        MemoraMenuLink(dividerLeadingInset: 0) {
          ShareInboxView()
        } label: {
          Text("共有からの取り込み")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        if !model.lifeLogEntries.isEmpty {
          MemoraMenuLink(dividerLeadingInset: 0) {
            JournalArchiveView()
          } label: {
            HStack(spacing: MemoraSpacing.sm) {
              Text("保管された記録")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text("\(model.lifeLogEntries.count)件")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
          .accessibilityIdentifier("settings.journalArchive")
        }
      } header: {
        MemoraFormHeader {
          Text("その他")
        }
      }
    }
    .navigationTitle("容量とバックアップ")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    .onAppear {
      refreshUsage()
      refreshOldAudio()
      refreshWeeklyPasswordState()
      #if DEBUG
      restoreDebugFixtureIfRequested()
      #endif
    }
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
    .confirmationDialog("90日より前の音声を削除しますか？", isPresented: $isBulkDeletePresented, titleVisibility: .visible) {
      Button("削除", role: .destructive) {
        model.removeAudio(olderThanDays: 90)
        refreshUsage()
        refreshOldAudio()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text(oldAudioRemovalMessage)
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
    .sheet(isPresented: $isExportOptionsPresented, onDismiss: {
      guard pendingExportRequested else { return }
      pendingExportRequested = false
      let recovery = exportRecoveryRequested
      let password = pendingExportPassword
      pendingExportPassword = nil
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(100))
        performExport(recoveringArchive: recovery, password: password)
      }
    }) {
      BackupExportOptionsView(isRecovery: exportRecoveryRequested) { password in
        pendingExportPassword = password
        pendingExportRequested = true
      }
    }
    .sheet(isPresented: $isRestorePasswordPresented, onDismiss: finishRestoreAccess) {
      if let url = pendingRestoreURL {
        BackupRestorePasswordView { password in
          await attemptRestore(url: url, password: password)
        }
      }
    }
    .sheet(isPresented: $isWeeklyPasswordPresented, onDismiss: refreshWeeklyPasswordState) {
      WeeklyBackupPasswordView { refreshWeeklyPasswordState() }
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

  private var oldAudioDescription: String {
    guard let oldAudio else { return "計算しています" }
    return oldAudio.count == 0
      ? "90日より前の音声はありません"
      : "\(oldAudio.count)件・\(StorageUsage.text(oldAudio.bytes))。文字起こしと要約は残ります"
  }

  private var oldAudioRemovalMessage: String {
    guard let oldAudio else { return "90日より前の音声を削除します。文字起こしと要約は残ります。元に戻せるのは、消した直後の数秒だけです。" }
    return "\(oldAudio.count)件・\(StorageUsage.text(oldAudio.bytes))の音声を削除します。文字起こしと要約は残ります。元に戻せるのは、消した直後の数秒だけです。"
  }

  private func refreshUsage() {
    breakdown = StorageUsage.current()
  }

  /// Counts old audio off the main actor once when the screen opens, instead
  /// of walking the media files every time the screen is drawn.
  private func refreshOldAudio() {
    oldAudio = nil
    let cutoff = Date.now.addingTimeInterval(-90 * 24 * 60 * 60)
    let audioSets = model.meetings
      .filter { $0.hasAudioFiles && $0.createdAt < cutoff }
      .map(\.managedAudioURLs)
    Task { @MainActor in
      let result = await Task.detached(priority: .utility) { () -> (count: Int, bytes: Int64) in
        var count = 0
        var bytes: Int64 = 0
        for urls in audioSets {
          count += 1
          for url in urls { bytes += StorageUsage.size(of: url) }
        }
        return (count, bytes)
      }.value
      oldAudio = result
    }
  }

  private var usageCard: some View {
    let total = max(breakdown.total, 1)
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text("使っている容量")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Text(StorageUsage.text(breakdown.total))
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .monospacedDigit()
      }
      GeometryReader { proxy in
        HStack(spacing: MemoraSpacing.xxs) {
          let audioWidth = proxy.size.width * CGFloat(breakdown.audio) / CGFloat(total)
          let photoWidth = proxy.size.width * CGFloat(breakdown.photos) / CGFloat(total)
          Capsule().fill(MemoraPalette.textPrimary).frame(width: max(0, audioWidth))
          Capsule().fill(MemoraPalette.textSecondary.opacity(0.55)).frame(width: max(0, photoWidth))
          Capsule().fill(MemoraPalette.border)
        }
      }
      .frame(height: MemoraSpacing.sm)
      .accessibilityHidden(true)

      VStack(spacing: MemoraSpacing.sm) {
        usageRow("音声", bytes: breakdown.audio, dot: MemoraPalette.textPrimary)
        usageRow("写真と資料", bytes: breakdown.photos, dot: MemoraPalette.textSecondary.opacity(0.55))
        usageRow("そのほか", bytes: breakdown.other, dot: MemoraPalette.border)
      }
    }
    .padding(.vertical, MemoraSpacing.xs)
    .accessibilityElement(children: .contain)
    .memoraEnter()
  }

  private func usageRow(_ title: String, bytes: Int64, dot: Color) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      Circle()
        .fill(dot)
        .frame(width: 7, height: 7)
        .accessibilityHidden(true)
      Text(title)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
      Spacer(minLength: MemoraSpacing.sm)
      Text(StorageUsage.text(bytes))
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .monospacedDigit()
    }
    .accessibilityElement(children: .combine)
  }

  private func workingOverlay(_ label: String) -> some View {
    VStack(spacing: MemoraSpacing.md) {
      MemoraSpinner(immediate: true)
      Text(label)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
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
    exportRecoveryRequested = recoveringArchive
    pendingExportRequested = false
    pendingExportPassword = nil
    isExportOptionsPresented = true
  }

  private func performExport(recoveringArchive: Bool, password: String?) {
    guard !isWorking else { return }
    statusMessage = nil
    activeWork = .exporting
    Task {
      defer { activeWork = nil }
      do {
        let url = try await BackupIdleTimer.run {
          if recoveringArchive {
            return try await model.makeArchiveRecoveryPackage(password: password)
          }
          return try await model.makeBackupPackage(password: password)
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

  #if DEBUG
  /// UI checks can supply an already prepared package in Documents through
  /// `-MEMORA_RESTORE_FIXTURE <folder name>` without driving the system picker.
  private func restoreDebugFixtureIfRequested() {
    guard !didRestoreDebugFixture, !isWorking else { return }
    let name = ProcessInfo.processInfo.environment["MEMORA_RESTORE_FIXTURE"]
      ?? UserDefaults.standard.string(forKey: "MEMORA_RESTORE_FIXTURE")
    guard let name, !name.isEmpty,
          name.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil,
          let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
    let folder = documents.appendingPathComponent(name, isDirectory: true)
    guard FileManager.default.fileExists(atPath: folder.appendingPathComponent(BackupPackage.manifestName).path) else { return }
    didRestoreDebugFixture = true
    restore(.success(folder))
  }
  #endif

  private func restore(_ result: Result<URL, any Error>) {
    guard case .success(let url) = result else {
      if case .failure(let error) = result, isCancellation(error) { return }
      errorMessage = "フォルダを選択できませんでした。"
      return
    }
    guard !isWorking else { return }
    statusMessage = nil
    let accessed = url.startAccessingSecurityScopedResource()
    activeWork = .restoring
    Task { @MainActor in
      do {
        let kind = try await BackupIdleTimer.run {
          try await BackupPackage.accessKind(at: url)
        }
        activeWork = nil
        switch BackupRestoreFlow.action(for: kind) {
        case .requestPassword:
          pendingRestoreURL = url
          pendingRestoreAccessed = accessed
          await presentRestorePassword()
        case .restoreWithoutPassword, .fail:
          performRestore(url: url, password: nil, accessed: accessed)
        }
      } catch {
        activeWork = nil
        switch BackupRestoreFlow.action(after: error) {
        case .restoreWithoutPassword, .requestPassword:
          // Detection could not classify the package; a restore attempt still
          // opens the password screen when the package turns out encrypted.
          performRestore(url: url, password: nil, accessed: accessed)
        case .fail:
          if accessed { url.stopAccessingSecurityScopedResource() }
          errorMessage = message(for: error)
        }
      }
    }
  }

  private func performRestore(url: URL, password: String?, accessed: Bool) {
    guard !isWorking else {
      if accessed { url.stopAccessingSecurityScopedResource() }
      return
    }
    statusMessage = nil
    activeWork = .restoring
    Task { @MainActor in
      var keepAccess = false
      defer {
        if accessed && !keepAccess { url.stopAccessingSecurityScopedResource() }
        activeWork = nil
        refreshUsage()
        refreshOldAudio()
      }
      do {
        try await BackupIdleTimer.run {
          try await model.restoreBackup(from: url, password: password)
        }
        statusMessage = "バックアップから復元しました。"
      } catch {
        switch BackupRestoreFlow.action(after: error) {
        case .requestPassword:
          keepAccess = true
          pendingRestoreURL = url
          pendingRestoreAccessed = accessed
          activeWork = nil
          await presentRestorePassword()
        default:
          errorMessage = message(for: error)
        }
      }
    }
  }

  @MainActor
  private func attemptRestore(url: URL, password: String) async -> String? {
    statusMessage = nil
    pendingRestoreSuccess = false
    activeWork = .restoring
    defer {
      activeWork = nil
      refreshUsage()
      refreshOldAudio()
    }
    do {
      try await BackupIdleTimer.run {
        try await model.restoreBackup(from: url, password: password)
      }
      pendingRestoreSuccess = true
      return nil
    } catch {
      return message(for: error)
    }
  }

  @MainActor
  private func presentRestorePassword() async {
    while isImporterPresented {
      try? await Task.sleep(for: .milliseconds(50))
    }
    try? await Task.sleep(for: .milliseconds(350))
    guard pendingRestoreURL != nil else { return }
    isRestorePasswordPresented = true
  }

  private func finishRestoreAccess() {
    if let url = pendingRestoreURL, pendingRestoreAccessed {
      url.stopAccessingSecurityScopedResource()
    }
    pendingRestoreURL = nil
    pendingRestoreAccessed = false
    if pendingRestoreSuccess {
      pendingRestoreSuccess = false
      statusMessage = "バックアップから復元しました。"
    }
  }

  private func refreshWeeklyPasswordState() {
    switch WeeklyBackupService.passwordState() {
    case .unset:
      weeklyPasswordConfigured = false
      weeklyPasswordUnreadable = false
      weeklyPasswordNeedsReset = false
    case .available:
      weeklyPasswordConfigured = true
      weeklyPasswordUnreadable = false
      weeklyPasswordNeedsReset = false
    case .unreadable:
      weeklyPasswordConfigured = false
      weeklyPasswordUnreadable = true
      weeklyPasswordNeedsReset = false
    case .missing:
      weeklyPasswordConfigured = false
      weeklyPasswordUnreadable = false
      weeklyPasswordNeedsReset = true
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

  private func recordCompletedShare(_ completed: Bool) {
    defer { shareRecordsBackup = false }
    guard BackupShareResult.shouldRecord(completed: completed, isBackup: shareRecordsBackup) else { return }
    let now = Date.now
    BackupPreferences.recordLastBackup(at: now)
    lastExportedAt = now.timeIntervalSince1970
  }

  private func cleanUpTemporaryBackup() {
    guard let url = temporaryBackupURL else { return }
    temporaryBackupURL = nil
    shareItems = []
    BackupSecureStorage.removeExportPackage(url)
  }

  private func message(for error: any Error) -> String {
    if let locked = BackupLockFailure.userMessage(
      for: error, protectedDataAvailable: ProtectedDataGate.isAvailable) {
      return locked
    }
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
    return error.memoraUserMessage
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
