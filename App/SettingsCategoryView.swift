import SwiftUI

/// Leaf settings keep their original bindings, permissions and confirmations.
struct SettingsCategoryView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage("memora.appLock") private var appLockEnabled = false
  @AppStorage("memora.appearance") private var appearance = AppearancePreference.migrate()
  @AppStorage("memora.haptics.enabled") private var hapticsEnabled = true
  @AppStorage(BackupPreferences.lastExportedAtKey) private var backupLastExportedAt = 0.0
  @AppStorage(TaskCompletionNotifier.enabledKey) private var completionNotifications = true
  #if DEBUG
  @AppStorage(NavigationEngine.defaultsKey) private var navigationEngine = NavigationEngine.defaultEngine
  #endif
  @State private var appLockError: String?
  #if DEBUG
  @State private var isDeleteConfirmationPresented = false
  @State private var confirmsDemoReplacement = false
  #endif
  @State private var summarySampleFailure: String?
  @State private var folderReviewFailure: String?

  var category: SettingsCategory
  var closeSettings: () -> Void = {}

  var body: some View {
    Group {
      if category == .workspace {
        WorkspaceSettingsView()
      } else if category == .integrations {
        IntegrationsView()
      } else if category == .transcription {
        SpeechRecognitionSettingsView()
      } else if category == .recorderDevice {
        ExternalRecorderSettingsView()
      } else if category == .aiModel {
        AISettingsView()
      } else if category == .recentlyDeleted {
        RecentlyDeletedView()
      } else {
        MemoraForm {
          switch category {
          case .voice: voiceSections
          case .summaryStyle: summaryStyleSections
          case .askAIMemory: askAIMemorySections
          case .appearance: appearanceSections
          case .privacy: privacySections
          case .data: dataSections
          case .about: aboutSections
          #if DEBUG
          case .diagnostics: diagnosticsSections
          #endif
          case .transcription, .recorderDevice, .aiModel, .integrations, .workspace, .recentlyDeleted: EmptyView()
          }
        }
        .memoraSettingsPage(category.title)
      }
    }
    .onDisappear {
      // A permission request the person walked away from must not surface its
      // alert on another screen later.
      AutoLocationLogger.shared.discardPendingEnable()
    }
    #if DEBUG
    .alert("既存の内容をデモデータに置き換えますか？", isPresented: $confirmsDemoReplacement) {
      Button("置き換える", role: .destructive) {
        guard model.currentTeamID == nil, model.isStoreWritable() else { return }
        model.loadSampleContent()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("このiPhoneの記録\(model.meetings.count)件、フォルダ\(model.spaces.count)件に加え、ジャーナル・タスク・人物・チャット履歴を置き換えます。")
    }
    .confirmationDialog("サンプルを空にしますか？", isPresented: $isDeleteConfirmationPresented, titleVisibility: .visible) {
      Button("空にする", role: .destructive) {
        model.deleteSampleContent()
        closeSettings()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("表示確認用のサンプルを削除します。作成した記録は残ります。")
    }
    #endif
    .alert("アプリロックを設定できません", isPresented: Binding(
      get: { appLockError != nil }, set: { if !$0 { appLockError = nil } }
    )) {
      Button("閉じる", role: .cancel) { appLockError = nil }
    } message: {
      Text(appLockError ?? "")
    }
    .tint(MemoraPalette.textPrimary)
  }

  private var voiceSections: some View {
    Group {
      Section {
        MemoraMenuLink {
          VoiceProfileView()
        } label: {
          SettingsValue(title: "声のプロフィール", value: voiceStatus, icon: .personWave2)
        }
      } header: { SettingsSectionTitle("声") }
      Section {
        MemoraMenuLink {
          SpeakerIdentificationSettingsView()
        } label: {
          SettingsValue(
            title: "話者識別",
            value: SpeakerModelAssets.isInstalled ? "モデル準備済み" : "モデル未取得",
            icon: .person2
          )
        }
      } header: {
        SettingsSectionTitle("録音後の解析")
      } footer: {
        Text("声の特徴量はこのiPhoneに保存し、録音後の話者分離に使います。")
      }
    }
  }

  private var voiceStatus: String {
    if model.speakerProfile != nil { return "登録済み" }
    return model.voiceProfile != nil ? "音声のみ" : "未登録"
  }

  private var summaryStyleSections: some View {
    Section {
      MemoraMenuLink { SummaryStyleSettingsView() } label: { SettingsLabel("要約スタイル", icon: .docText) }
      MemoraMenuLink { SummaryTemplateMarketplaceView() } label: { SettingsLabel("要約テンプレート", icon: .docOnDoc) }
      MemoraMenuLink { OccupationSelectionView() } label: {
        SettingsValue(title: "仕事・活動", value: model.occupationSummary, icon: .briefcase)
      }
      MemoraMenuLink { JobsStatusView() } label: {
        SettingsValue(title: "処理の状況", value: jobsStatusValue, icon: .checklist)
      }
    } header: { SettingsSectionTitle("要約") }
  }

  /// Stopped work is named as such; a quiet queue stays quiet.
  private var jobsStatusValue: String {
    let rows = model.jobStatusRows
    let needsAction = rows.filter(\.needsUserAction).count
    if needsAction > 0 { return "要確認 \(needsAction)件" }
    return rows.isEmpty ? "なし" : "\(rows.count)件"
  }

  private var askAIMemorySections: some View {
    Section {
      MemoraMenuLink { SkillsView() } label: { SettingsLabel("スキル", icon: .docRichtext) }
      MemoraMenuLink { AIMemoryView() } label: {
        SettingsValue(title: "記憶", value: model.isAIMemoryEnabled ? "\(model.aiMemories.count)件" : "オフ", icon: .noteText)
      }
      MemoraMenuLink { ResidentAgentsView() } label: {
        SettingsValue(
          title: "常駐エージェント",
          value: model.residentLLM == nil ? "未設定" : "オン（\(model.residentAgents.filter(\.isEnabled).count)件）",
          icon: .clockArrowCirclepath
        )
      }
    } header: { SettingsSectionTitle("Ask AI") }
  }

  private var appearanceSections: some View {
    Section {
      Picker(selection: $appearance) {
        ForEach(AppearancePreference.allCases) { preference in Text(preference.label).tag(preference) }
      } label: { SettingsLabel("外観", icon: .moonFill) }
      Toggle(isOn: $hapticsEnabled) {
        SettingsLabel("触覚フィードバック", icon: .iphone)
      }
      Toggle(isOn: $completionNotifications) {
        SettingsLabel("文字起こし・要約の完了通知", icon: .bellFill)
      }
    } header: {
      SettingsSectionTitle("表示と通知")
    } footer: {
      Text("アプリを閉じている間に完了したときや、確認が必要な失敗を知らせます。アプリロック中は記録名を出しません。")
    }
  }

  private var privacySections: some View {
    Section {
      Toggle(isOn: Binding(get: { appLockEnabled }, set: { enabled in
        if enabled, let message = AppLockService.availabilityMessage() {
          appLockError = message
        } else {
          appLockEnabled = enabled
        }
      })) {
        SettingsLabel("Face IDでロック", icon: .faceidFill)
      }

      MemoraMenuLink {
        PrivacyStorageView()
      } label: {
        SettingsLabel("データの保存先と外部送信", icon: .lockShieldFill)
      }
    } header: {
      SettingsSectionTitle("ロックと外部送信")
    } footer: {
      Text("録音中はロックしません。")
    }
  }

  private var dataSections: some View {
    Group {
      Section {
        MemoraMenuLink {
          StorageUsageView()
        } label: {
          SettingsLabel("保存容量", icon: .internaldriveFill)
        }

        LabeledContent {
          Text(model.cloudStorageStatus)
        } label: {
          SettingsLabel("クラウド保管", icon: .cloudFill)
        }

        MemoraMenuLink {
          ComposerDraftRecoveryView()
        } label: {
          SettingsLabel("Ask AIの下書き", icon: .docText)
        }

        MemoraMenuLink {
          SettingsBackupView()
        } label: {
          SettingsLabel("バックアップ", icon: .externaldriveFill)
        }

        MemoraMenuLink {
          ShareInboxView()
        } label: {
          SettingsLabel("共有からの取り込み", icon: .tray)
        }
      } header: {
        SettingsSectionTitle("保存とバックアップ")
      } footer: {
        Text("最後のバックアップ: \(BackupPreferences.ageText(since: backupLastExportedAt > 0 ? Date(timeIntervalSince1970: backupLastExportedAt) : nil))")
      }

      if !model.lifeLogEntries.isEmpty {
        Section {
          MemoraMenuLink {
            JournalArchiveView()
          } label: {
            LabeledContent {
              Text("\(model.lifeLogEntries.count)件")
            } label: {
              SettingsLabel("保管された記録", icon: .calendar)
            }
          }
          .accessibilityIdentifier("settings.journalArchive")
        } header: {
          SettingsSectionTitle("ジャーナル")
        } footer: {
          Text("保存済みの記録はここで読めます。新しい日記の作成、移動履歴の自動記録、カレンダー表示は終了しています。記録は削除されず、バックアップと復元の対象です。")
        }
      }
    }
  }

  private var aboutSections: some View {
    Group {
      Section {
        MemoraMenuLink {
          SettingsNotesView()
        } label: {
          SettingsLabel("ヘルプ", icon: .questionmarkCircleFill)
        }
        LabeledContent {
          Text(Bundle.main.appVersion)
        } label: {
          SettingsLabel("バージョン", icon: .infoCircleFill)
        }
      } header: {
        SettingsSectionTitle("サポート")
      }

      Section {
        MemoraMenuLink {
          LegalDocumentView(document: .terms)
        } label: {
          SettingsLabel("利用規約", icon: .docText)
        }
        MemoraMenuLink {
          LegalDocumentView(document: .privacy)
        } label: {
          SettingsLabel("プライバシーポリシー", icon: .lockShieldFill)
        }
      } header: { SettingsSectionTitle("法務") }

      Section {
        MemoraMenuLink {
          OpenSourceLicensesView()
        } label: {
          SettingsLabel("オープンソースライセンス", icon: .docText)
        }
        .accessibilityIdentifier("settings.openSourceLicenses.open")
      } header: { SettingsSectionTitle("ライセンス") }
    }
  }

  private var diagnosticsSections: some View {
    Group {
      Section {
        MemoraMenuLink {
          AudioDiagnosticsView()
        } label: {
          SettingsLabel("音声処理の計測", icon: .stopwatchFill)
        }
      } header: { SettingsSectionTitle("音声の計測") }
      #if DEBUG
      Section {
        Picker("描画エンジン", selection: $navigationEngine) {
          ForEach(NavigationEngine.allCases) { engine in
            Text(engine.title).tag(engine)
          }
        }
        .pickerStyle(.inline)
        Text(navigationEngine.detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        LabeledContent("Active", value: navigationEngine.title)
        LabeledContent("Build", value: "Debug")
        LabeledContent("Upstream", value: "51fb191")
        LabeledContent("Git", value: Bundle.main.infoDictionary?["MemoraGitCommit"] as? String ?? "not embedded")
        TimelineView(.periodic(from: .now, by: 1)) { _ in
          let diagnostics = NavigationDiagnostics.shared.snapshot()
          Group {
            LabeledContent("Native Lens", value: navigationEngine == .reference
              ? (diagnostics.nativeLensDetected ? "Detected" : "Not detected")
              : "Production")
            LabeledContent("Fallback", value: navigationEngine == .reference
              ? (diagnostics.fallbackActive ? "Active" : "Inactive")
              : "Not used")
            LabeledContent("UIUpdateLink", value: diagnostics.updateLinkActive ? "Running" : "Idle")
            LabeledContent("Icon renders", value: "\(diagnostics.iconRenderCount)")
            LabeledContent("show / updateUIView", value: "\(diagnostics.showCount) / \(diagnostics.updateUIViewCount)")
          }
        }
        Text("Reference は開発専用です。一般公開ビルドには含まれません。切り替え後はアプリを再起動すると、両エンジンの状態が混ざりません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      } header: { SettingsSectionTitle("ナビゲーション") }
      #endif
      Section {
        #if DEBUG
        Button("画面確認用のサンプルを追加", icon: .rectangleStackFill) {
          summarySampleFailure = nil
          if model.handlingPersistenceFailureLocally({ model.addScreenReviewSamples() }) {
            closeSettings()
          } else {
            summarySampleFailure = "サンプルを追加できませんでした。既存の記録は変更していません。"
          }
        }
        .disabled(model.currentTeamID != nil || model.isRestoring)
        .accessibilityIdentifier("screenReview.samples.add")
        Text("文字起こし前・要約前・処理中・失敗・完了の記録と、ジャーナル・タスク・資料・チャット履歴を追加します。既存のデータは残り、繰り返し押しても重複しません。")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        Button("フォルダ表示の検証データを追加", icon: .folderBadgePlus) {
          folderReviewFailure = nil
          if model.handlingPersistenceFailureLocally({ model.addFolderReviewSamples() }) {
            closeSettings()
          } else {
            folderReviewFailure = "フォルダの検証データを追加できませんでした。既存の記録は変更していません。"
          }
        }
        .disabled(model.currentTeamID != nil || model.isRestoring)
        .accessibilityIdentifier("folderReview.samples.add")
        Button("フォルダ表示の検証データを削除", icon: .trash) {
          folderReviewFailure = nil
          if model.handlingPersistenceFailureLocally({ model.removeFolderReviewSamples() }) {
            closeSettings()
          } else {
            folderReviewFailure = "フォルダの検証データを削除できませんでした。"
          }
        }
        .disabled(model.currentTeamID != nil || model.isRestoring)
        .accessibilityIdentifier("folderReview.samples.remove")
        Text("0件・1件・大量・長い名前・同名・ピン留め・お気に入り・サブフォルダ・アーカイブを含む18フォルダを追加します。既存のデータは残ります。")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        if let folderReviewFailure {
          Text(folderReviewFailure).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.danger)
        }
        #endif
        Button("要約済み音声のサンプルを見る", icon: .docText) {
          summarySampleFailure = nil
          if model.handlingPersistenceFailureLocally({ model.openSummarizedAudioSample() }) {
            closeSettings()
          } else {
            summarySampleFailure = "サンプルを保存できませんでした。既存の記録は変更していません。保存先を確認して、もう一度お試しください。"
          }
        }
        .disabled(model.currentTeamID != nil || model.isRestoring)
        .accessibilityIdentifier("summary.sample.open")
        .accessibilityHint("表示用の架空データを1件追加します。既存の記録は置き換えません。音声やAI処理は含みません")
        if let summarySampleFailure {
          Text(summarySampleFailure).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.danger)
            .accessibilityIdentifier("summary.sample.failure")
        }

        #if DEBUG
        MemoraMenuLink {
          StateGalleryView()
        } label: {
          SettingsLabel("状態と復旧UIを確認", icon: .rectangleStackFill)
        }
        #endif

        #if DEBUG
        MemoraMenuLink {
          PerformanceLogView()
        } label: {
          SettingsLabel("計測と自己チェック（ビルド比較用）", icon: .stopwatchFill)
        }

        #endif
      } header: { SettingsSectionTitle("表示と動作") }
      #if DEBUG
      Section {
        Button("デモデータに置き換える", icon: .arrowClockwise, role: .destructive) {
          confirmsDemoReplacement = true
        }
        .disabled(model.currentTeamID != nil || model.isRestoring || model.isStoreProtected)

        Button("表示用サンプルを削除", icon: .tray, role: .destructive) {
          isDeleteConfirmationPresented = true
        }
      } header: { SettingsSectionTitle("開発用のデータ操作") }
      #endif
    }
  }
}
