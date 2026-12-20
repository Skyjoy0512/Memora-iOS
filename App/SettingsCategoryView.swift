import SwiftUI

/// Leaf settings keep their original bindings, permissions and confirmations.
struct SettingsCategoryView: View {
  @Environment(MemoraModel.self) private var model
  @AppStorage("memora.transcriptionEngine") private var transcriptionEngine = TranscriptionEngine.automatic
  @AppStorage("memora.transcriptionLanguage") private var transcriptionLanguage = RecognitionLanguage.japanese
  @AppStorage("memora.appLock") private var appLockEnabled = false
  @AppStorage("memora.appearance") private var appearance = AppearancePreference.migrate()
  @AppStorage("memora.haptics.enabled") private var hapticsEnabled = true
  #if DEBUG
  @AppStorage(NavigationEngine.defaultsKey) private var navigationEngine = NavigationEngine.defaultEngine
  #endif
  @State private var appLockError: String?
  @State private var isSignOutConfirmationPresented = false
  @State private var isAccountDeletionPresented = false
  #if DEBUG
  @State private var isDeleteConfirmationPresented = false
  @State private var confirmsDemoReplacement = false
  #endif
  @State private var summarySampleFailure: String?
  @State private var folderReviewFailure: String?
  @State private var isPlanPresented = false
  @State private var isAuthPresented = false

  var category: SettingsCategory
  var closeSettings: () -> Void = {}

  var body: some View {
    Group {
      if category == .workspace {
        WorkspaceSettingsView()
      } else if category == .integrations {
        IntegrationsView()
      } else {
        MemoraForm {
          switch category {
          case .account: accountSections
          case .plan: planSections
          case .appearance: appearanceSections
          case .recording: recordingSections
          case .ai: aiSections
          case .journal: journalSections
          case .privacy: privacySections
          case .data: dataSections
          case .about: aboutSections
          #if DEBUG
          case .diagnostics: diagnosticsSections
          #endif
          case .integrations, .workspace: EmptyView()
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
      .sheet(isPresented: $isPlanPresented) {
        PaywallView()
      }
      .sheet(isPresented: $isAuthPresented) {
        AuthView(showsClose: false)
      }
      .confirmationDialog("サインアウトしますか？", isPresented: $isSignOutConfirmationPresented, titleVisibility: .visible) {
        Button("サインアウト", role: .destructive) {
          if model.account?.provider == .chatGPT || model.isChatGPTSignedIn {
            Task { await model.signOutOfChatGPT() }
          } else {
            model.signOut()
          }
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("このiPhoneの録音と議事録はそのまま残ります。")
      }
      .confirmationDialog("アカウントを削除しますか？", isPresented: $isAccountDeletionPresented, titleVisibility: .visible) {
        Button("削除", role: .destructive) {
          model.deleteAccount()
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("アカウントと同期データを削除します。取り消せません。")
      }
      #if DEBUG
      .alert("既存の内容をデモデータに置き換えますか？", isPresented: $confirmsDemoReplacement) {
        Button("置き換える", role: .destructive) {
          guard model.currentTeamID == nil, model.isStoreWritable() else { return }
          model.loadSampleContent()
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("この端末の記録\(model.meetings.count)件、プロジェクト\(model.spaces.count)件に加え、ジャーナル・タスク・人物・質問履歴を置き換えます。")
      }
      .confirmationDialog("サンプルを空にしますか？", isPresented: $isDeleteConfirmationPresented, titleVisibility: .visible) {
        Button("空にする", role: .destructive) {
          model.deleteSampleContent()
          closeSettings()
        }
        Button("キャンセル", role: .cancel) {}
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

  private var accountSections: some View {
    Group {
        Section {
          if let account = model.account {
            LabeledContent {
              Text(account.provider.label)
                .foregroundStyle(.secondary)
            } label: {
              Label {
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(account.displayName)
                    .font(.body.weight(.medium))
                  Text(account.email)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
              } icon: {
                SettingsIcon(icon: .personCropCircleFill)
              }
            }

            Button {
              isSignOutConfirmationPresented = true
            } label: {
              SettingsLabel("サインアウト", icon: .rectanglePortraitAndArrowRight)
            }
          } else if model.isChatGPTSignedIn {
            Button("ChatGPTの連携を解除", icon: .rectanglePortraitAndArrowRight) {
              isSignOutConfirmationPresented = true
            }
          } else {
            Button {
              isAuthPresented = true
            } label: {
              LabeledContent {
                Text("このiPhoneのみ")
                  .foregroundStyle(.secondary)
              } label: {
                SettingsLabel("サインイン / 新規登録", icon: .personBadgeKey)
              }
            }
          }
        } header: {
          Text("アカウント")
        } footer: {
          Text(model.chatGPTSignInFailureMessage ?? "サインイン情報はこのiPhoneに保存されます。クラウド同期は未接続です。クラウドAIのAPIキーは「AIと要約」で設定できます。")
        }

        if model.isSignedIn {
          Section {
            Button("アカウントを削除", icon: .personCropCircleBadgeXmark, role: .destructive) {
              isAccountDeletionPresented = true
            }
          } footer: {
            Text("アカウントと同期データを削除します。このiPhoneに保存した録音は残ります。")
          }
        }
    }
  }

  private var planSections: some View {
    Group {
        Section {
          Button {
            isPlanPresented = true
          } label: {
            LabeledContent {
              Text(model.planName)
                .foregroundStyle(.secondary)
            } label: {
              SettingsLabel("プラン", icon: .crownFill)
            }
          }

          NavigationLink {
            AICreditsView()
          } label: {
            LabeledContent {
              Text(model.memoraCreditStatus)
            } label: {
              SettingsLabel("AIクレジット", icon: .sparklesRectangleStack)
            }
          }

          NavigationLink {
            LicenseActivationView()
          } label: {
            LabeledContent {
              Text(model.activeLicense?.company ?? "未登録")
            } label: {
              SettingsLabel("法人ライセンス", icon: .building2Fill)
            }
          }

          if model.hasTeamPlan {
            NavigationLink {
              TeamSharesView()
            } label: {
              LabeledContent {
                Text(model.cloudSharing.receivedItems.isEmpty ? "なし" : "\(model.cloudSharing.receivedItems.count)件")
              } label: {
                SettingsLabel("チーム共有", icon: .person3Fill)
              }
            }
          } else {
            Button {
              isPlanPresented = true
            } label: {
              LabeledContent {
                Text("プラン条件あり・共有にはiCloud設定が必要")
                  .foregroundStyle(.secondary)
              } label: {
                SettingsLabel("チーム共有", icon: .person3Fill)
              }
            }
          }
        } header: {
          Text("プランと利用状況")
        } footer: {
          Text("購入は未接続です。プランの変更は端末の設定のみで、課金されません。")
        }


    }
  }

  private var appearanceSections: some View {
    Group {
        Section {
          Picker(selection: $appearance) {
            ForEach(AppearancePreference.allCases) { preference in Text(preference.label).tag(preference) }
          } label: { SettingsLabel("外観", icon: .moonFill) }
          Toggle(isOn: $hapticsEnabled) {
            SettingsLabel("触覚フィードバック", icon: .iphone)
          }
        } header: {
          Text("表示と操作")
        }


    }
  }

  private var recordingSections: some View {
    Group {
        Section("文字起こし") {
          NavigationLink { SpeechRecognitionSettingsView() } label: {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              SettingsLabel("文字起こしの設定", icon: .waveform)
              Text("方式：\(transcriptionEngine.label)")
              Text("言語：\(transcriptionLanguage.label)")
            }
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        Section("音声") {
          NavigationLink { VoiceProfileView() } label: { SettingsLabel("声のプロフィール", icon: .personWave2) }
          NavigationLink { SpeakerIdentificationSettingsView() } label: { SettingsLabel("話者識別", icon: .person2) }
        }
        Section("デバイス") {
          NavigationLink {
            ExternalRecorderSettingsView()
          } label: {
            LabeledContent {
              Text(model.omiPairingManager.state.shortLabel)
            } label: {
              SettingsLabel("外部レコーダー", icon: .dotRadiowavesLeftAndRightFill)
            }
          }
        }


    }
  }

  private var aiSections: some View {
    Group {
        Section("モデル") {
          NavigationLink { AISettingsView() } label: {
            SettingsValue(title: "AIモデル", value: model.registeredLLMs.selectedModel?.name ?? (model.aiEngine == .cloud ? model.aiProvider.label : model.aiEngine.label), icon: .sparkles)
          }
        }
        Section("要約") {
          NavigationLink { SummaryStyleSettingsView() } label: { SettingsLabel("要約スタイル", icon: .docText) }
          NavigationLink { SummaryTemplateMarketplaceView() } label: { SettingsLabel("要約テンプレート", icon: .docOnDoc) }
          NavigationLink { OccupationSelectionView() } label: {
            SettingsValue(title: "仕事・活動", value: model.occupationSummary, icon: .briefcase)
          }
          NavigationLink { JobsStatusView() } label: {
            SettingsValue(title: "処理の状況", value: jobsStatusValue, icon: .checklist)
          }
        }
        Section("Ask AI") {
          NavigationLink { SkillsView() } label: { SettingsLabel("スキル", icon: .docRichtext) }
          NavigationLink { AIMemoryView() } label: {
            SettingsValue(title: "メモリ", value: model.isAIMemoryEnabled ? "\(model.aiMemories.count)件" : "オフ", icon: .noteText)
          }
          NavigationLink { ResidentAgentsView() } label: {
            SettingsValue(title: "常駐エージェント", value: model.residentLLM == nil ? "未設定" : "オン（\(model.residentAgents.filter(\.isEnabled).count)件）", icon: .clockArrowCirclepath)
          }
        }
    }
  }

  /// Stopped work is named as such; a quiet queue stays quiet.
  private var jobsStatusValue: String {
    let rows = model.jobStatusRows
    let needsAction = rows.filter(\.needsUserAction).count
    if needsAction > 0 { return "要確認 \(needsAction)件" }
    return rows.isEmpty ? "なし" : "\(rows.count)件"
  }

  private var journalSections: some View {
    Group {
        Section {
          NavigationLink {
            JournalArchiveView()
          } label: {
            LabeledContent {
              Text(model.lifeLogEntries.isEmpty ? "なし" : "\(model.lifeLogEntries.count)件")
            } label: {
              SettingsLabel("保管された記録", icon: .calendar)
            }
          }
        } header: {
          Text("ジャーナル")
        } footer: {
          Text("保存済みの記録はここで読めます。新しい日記の作成、移動履歴の自動記録、カレンダー表示は終了しています。記録は削除されず、バックアップと復元の対象です。")
        }
    }
  }

  private var privacySections: some View {
    Group {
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

          NavigationLink {
            PrivacyStorageView()
          } label: {
            SettingsLabel("データの保存先", icon: .lockShieldFill)
          }

        } footer: {
          Text("録音中はロックしません。")
        }

    }
  }

  private var dataSections: some View {
    Group {
        Section {
          NavigationLink {
            StorageUsageView()
          } label: {
            SettingsLabel("保存容量", icon: .internaldriveFill)
          }

          LabeledContent {
            Text(model.cloudStorageStatus)
          } label: {
            SettingsLabel("クラウド保管", icon: .cloudFill)
          }

          NavigationLink {
            ComposerDraftRecoveryView()
          } label: {
            SettingsLabel("Ask AIの下書き", icon: .docText)
          }

          NavigationLink {
            SettingsBackupView()
          } label: {
            SettingsLabel("バックアップ", icon: .externaldriveFill)
          }

          NavigationLink {
            ShareInboxView()
          } label: {
            SettingsLabel("共有からの取り込み", icon: .tray)
          }

          NavigationLink {
            RecentlyDeletedView()
          } label: {
            LabeledContent {
              let count = model.trashedRecords.count + model.trashedLifeLogEntries.count
              Text(count == 0 ? "なし" : "\(count)件")
            } label: {
              SettingsLabel("最近削除した項目", icon: .trashFill)
            }
          }
        } header: {
          Text("保存とバックアップ")
        }


    }
  }

  private var aboutSections: some View {
    Group {
        Section {
          NavigationLink {
            SettingsNotesView()
          } label: {
            SettingsLabel("ヘルプ", icon: .questionmarkCircleFill)
          }
          NavigationLink {
            PrivacyStorageView()
          } label: {
            SettingsLabel("データの保存先と外部送信", icon: .handRaisedFill)
          }
          LabeledContent {
            Text(Bundle.main.appVersion)
          } label: {
            SettingsLabel("バージョン", icon: .infoCircleFill)
          }
        } header: {
          Text("サポート")
        }

        Section("法務") {
          NavigationLink {
            LegalDocumentView(document: .terms)
          } label: {
            SettingsLabel("利用規約", icon: .docText)
          }
          NavigationLink {
            LegalDocumentView(document: .privacy)
          } label: {
            SettingsLabel("プライバシーポリシー", icon: .lockShieldFill)
          }
        }


    }
  }

  private var diagnosticsSections: some View {
    Group {
        Section("音声の計測") {
          NavigationLink {
            AudioDiagnosticsView()
          } label: {
            SettingsLabel("音声処理の計測", icon: .stopwatchFill)
          }
        }
        #if DEBUG
        Section("ナビゲーション") {
          Picker("描画エンジン", selection: $navigationEngine) {
            ForEach(NavigationEngine.allCases) { engine in
              Text(engine.title).tag(engine)
            }
          }
          .pickerStyle(.inline)
          Text(navigationEngine.detail)
            .font(.footnote)
            .foregroundStyle(.secondary)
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
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        #endif
        Section("表示と動作") {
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
          Text("文字起こし前・要約前・処理中・失敗・完了の記録と、ジャーナル・タスク・資料・質問履歴を追加します。既存のデータは残り、繰り返し押しても重複しません。")
            .font(.footnote).foregroundStyle(.secondary)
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
            .font(.footnote).foregroundStyle(.secondary)
          if let folderReviewFailure {
            Text(folderReviewFailure).font(.footnote).foregroundStyle(MemoraPalette.danger)
          }
          #endif
          Button("要約済み音声のサンプルを見る", icon: .docText) {
            summarySampleFailure = nil
            if model.handlingPersistenceFailureLocally({ model.openSummarizedAudioSample() }) {
              closeSettings()
            } else {
              summarySampleFailure = "サンプルを保存できませんでした。既存の記録は変更していません。保存先を確認して再試行してください。"
            }
          }
          .disabled(model.currentTeamID != nil || model.isRestoring)
          .accessibilityIdentifier("summary.sample.open")
          .accessibilityHint("表示用の架空データを1件追加します。既存の記録は置き換えません。音声やAI処理は含みません")
          if let summarySampleFailure {
            Text(summarySampleFailure).font(.footnote).foregroundStyle(MemoraPalette.danger)
              .accessibilityIdentifier("summary.sample.failure")
          }

          #if DEBUG
          NavigationLink {
            StateGalleryView()
          } label: {
            SettingsLabel("状態と復旧UIを確認", icon: .rectangleStackFill)
          }
          #endif

          #if DEBUG
          NavigationLink {
            PerformanceLogView()
          } label: {
            SettingsLabel("計測と自己チェック（ビルド比較用）", icon: .stopwatchFill)
          }

          Button("初回体験をもう一度見る", icon: .arrowCounterclockwise) {
            model.replayOnboarding()
            closeSettings()
          }

          #endif
        }
        #if DEBUG
        Section("開発用のデータ操作") {
          Button("デモデータに置き換える", icon: .arrowClockwise, role: .destructive) {
            confirmsDemoReplacement = true
          }
          .disabled(model.currentTeamID != nil || model.isRestoring || model.isStoreProtected)

          Button("表示用サンプルを削除", icon: .tray, role: .destructive) {
            isDeleteConfirmationPresented = true
          }
        }
        #endif
    }
  }


}
