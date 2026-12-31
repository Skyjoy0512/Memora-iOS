import SwiftUI

/// Leaf settings keep their original bindings, permissions and confirmations.
struct SettingsCategoryView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dismiss) private var dismiss
  @AppStorage("memora.appearance") private var appearance = AppearancePreference.migrate()
  @AppStorage("memora.haptics.enabled") private var hapticsEnabled = true
  @AppStorage(TaskCompletionNotifier.enabledKey) private var completionNotifications = true
  @AppStorage(DailyNotice.beforeMeetingKey) private var beforeMeetingNotice = false
  @AppStorage(DailyNotice.eveningKey) private var eveningNotice = false
  @State private var showsWhatsNew = false
  @State private var showsSupportNotice = false
  #if DEBUG
  @AppStorage(NavigationEngine.defaultsKey) private var navigationEngine = NavigationEngine.defaultEngine
  @State private var isDeleteConfirmationPresented = false
  @State private var confirmsDemoReplacement = false
  #endif
  @State private var summarySampleFailure: String?
  @State private var folderReviewFailure: String?

  var category: SettingsCategory
  var closeSettings: () -> Void = {}

  var body: some View {
    Group {
      switch category {
      case .transcription:
        SpeechRecognitionSettingsView()
      case .voice:
        SpeakerIdentificationSettingsView()
      case .recorderDevice:
        ExternalRecorderSettingsView()
      case .aiModel:
        AISettingsView()
      case .summaryStyle:
        SummaryStyleSettingsView()
      case .askAIMemory:
        AIMemoryView()
      case .integrations:
        IntegrationsView()
      case .workspace:
        WorkspaceSettingsView()
      case .notifications:
        MemoraForm {
          notificationSections
        }
        .memoraSettingsPage(category.title)
        .memoraBackButton()
      case .appearance:
        MemoraForm {
          appearanceSections
        }
        .memoraSettingsPage(category.title)
        .memoraBackButton()
      case .privacy:
        PrivacyStorageView()
      case .data:
        SettingsBackupView()
      case .recentlyDeleted:
        RecentlyDeletedView()
      case .about:
        MemoraForm {
          aboutSections
        }
        .memoraSettingsPage(category.title)
        .memoraBackButton()
      #if DEBUG
      case .diagnostics:
        MemoraForm {
          diagnosticsSections
        }
        .memoraSettingsPage(category.title)
        .memoraBackButton()
      #endif
      }
    }
    .onDisappear {
      // A permission request the person walked away from must not surface its
      // alert on another screen later.
      AutoLocationLogger.shared.discardPendingEnable()
    }
    .sheet(isPresented: $showsWhatsNew) {
      WhatsNewSheet()
    }
    .alert("サポートに連絡する", isPresented: $showsSupportNotice) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("お問い合わせ先は準備中です。ヘルプをご確認ください。")
    }
    #if DEBUG
    .alert("既存の内容をデモデータに置き換えますか？", isPresented: $confirmsDemoReplacement) {
      Button("置き換える", role: .destructive) {
        guard model.currentTeamID == nil, model.isStoreWritable() else { return }
        model.loadSampleContent()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("このiPhoneのノート\(model.meetings.count)件、フォルダ\(model.spaces.count)件に加え、ジャーナル・タスク・人物・チャット履歴を置き換えます。")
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
    .tint(MemoraPalette.textPrimary)
  }

  /// Keeps the app-lock prerequisite in this screen for existing contracts.
  private func appLockAvailabilityMessage() -> String? {
    AppLockService.availabilityMessage()
  }

  @ViewBuilder
  private var appearanceSections: some View {
    Section {
      HStack(spacing: MemoraSpacing.sm) {
        ForEach(AppearancePreference.allCases) { preference in
          appearanceOption(preference)
        }
      }
      .padding(.vertical, MemoraSpacing.xs)
      .memoraEnter()
    } header: {
      MemoraFormHeader {
        Text("明るさ")
      }
    }

    Section {
      Toggle(isOn: $hapticsEnabled) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("さわった時に震える")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("録音の開始、できあがり、保存")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }.memoraFormRow()
      }
      .tint(MemoraPalette.switchOn)
      .memoraEnter()
    } footer: {
      MemoraFormFooter {
        Text("文字の大きさと、動きを減らす設定は、iPhoneの設定に合わせます。")
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  @ViewBuilder
  private var notificationSections: some View {
    Section {
      Toggle(isOn: $completionNotifications) {
        Text("文字起こしと要約ができた時")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .tint(MemoraPalette.switchOn)
      .memoraEnter()

      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("タスクの期限")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("タスクを開いて、期限の日の知らせを入れます")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(remindingTaskCount)件")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .memoraFormRow()
      .accessibilityElement(children: .combine)
      .memoraEnter()

      noticeToggle("会議の10分前", detail: "前回決まらなかったことがある時だけ", isOn: $beforeMeetingNotice)
      noticeToggle("1日の終わり", detail: "会議か、終わったタスクがあった日だけ", isOn: $eveningNotice)

      upcomingSettingRow("確認が必要な時")
    } footer: {
      MemoraFormFooter {
        Text("アプリをロックしている時は、お知らせにノートの名前を出しません。")
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func noticeToggle(_ title: LocalizedStringKey, detail: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
    Toggle(isOn: isOn) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(detail)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .tint(MemoraPalette.switchOn)
    .memoraEnter()
    .onChange(of: isOn.wrappedValue) { _, turnedOn in
      Task {
        // Without permission the switch would promise something that never comes.
        if turnedOn, await TaskReminderScheduler.requestAuthorization() == false { isOn.wrappedValue = false }
        model.refreshEveningNotice()
      }
    }
  }

  private var remindingTaskCount: Int {
    model.ownTasks.filter { !$0.isCompleted && $0.remindsAtDue && $0.dueDate != nil }.count
  }

  private func appearanceOption(_ preference: AppearancePreference) -> some View {
    let isSelected = appearance == preference
    let radius = MemoraSpacing.lg + MemoraSpacing.xxs
    return VStack(spacing: MemoraSpacing.sm) {
      ZStack {
        if preference == .system {
          appearancePreview(.light)
          appearancePreview(.dark)
            .mask {
              GeometryReader { proxy in
                Path { path in
                  path.move(to: CGPoint(x: proxy.size.width * 0.58, y: 0))
                  path.addLine(to: CGPoint(x: proxy.size.width, y: 0))
                  path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height))
                  path.addLine(to: CGPoint(x: 0, y: proxy.size.height))
                  path.closeSubpath()
                }
                .fill(MemoraPalette.textPrimary)
              }
            }
        } else {
          appearancePreview(preference)
        }
      }
      .frame(width: 92, height: 128)
      .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
      .overlay {
        if isSelected {
          RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
        }
      }
      Text(preference.shortLabel)
        .font(MemoraTypography.metadata.weight(isSelected ? .semibold : .regular))
        .foregroundStyle(MemoraPalette.textPrimary)
    }
    .frame(maxWidth: .infinity)
    .contentShape(Rectangle())
    .onTapGesture(coordinateSpace: .global) { location in
      selectAppearance(preference, origin: location)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(preference.shortLabel)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    .accessibilityAction {
      selectAppearance(preference, origin: nil)
    }
  }

  private func selectAppearance(_ preference: AppearancePreference, origin: CGPoint?) {
    guard appearance != preference else { return }
    InteractionFeedback.shared.send(.selection)
    guard !reduceMotion, let origin else {
      withTransaction(Transaction(animation: nil)) {
        appearance = preference
      }
      return
    }
    AppearanceRevealPresenter.perform(from: origin) {
      appearance = preference
    }
  }

  private func appearancePreview(_ scheme: AppearancePreference) -> some View {
    let isDark = scheme == .dark
    return ZStack(alignment: .bottom) {
      Rectangle()
        .fill(isDark ? MemoraPalette.background : MemoraPalette.secondaryBackground)
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous)
          .fill(MemoraTone.sora.ink(isDark: isDark).surface)
          .frame(maxWidth: .infinity)
          .frame(height: 38)
        Capsule()
          .fill(MemoraPalette.textPrimary)
          .frame(width: 36, height: 5)
        Capsule()
          .fill(MemoraPalette.textSecondary.opacity(0.55))
          .frame(width: 28, height: 4)
        Spacer(minLength: 0)
        Capsule()
          .fill(MemoraPalette.card)
          .frame(width: 52, height: 16)
      }
      .padding(MemoraSpacing.md)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .environment(\.colorScheme, isDark ? .dark : .light)
    .accessibilityHidden(true)
  }

  private func upcomingSettingRow(_ title: String) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Text("準備中")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.horizontal, MemoraSpacing.sm)
        .padding(.vertical, MemoraSpacing.xxs)
        .background(MemoraPalette.selection, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(title)、準備中")
  }

  /// Kept for existing contracts; the journal archive remains reachable from
  /// the capacity and backup screen.
  @ViewBuilder
  private var dataSections: some View {
    if !model.lifeLogEntries.isEmpty {
      Section {
        MemoraMenuLink {
          JournalArchiveView()
        } label: {
          SettingsLabel("保管された記録", icon: .calendar)
        }
        .accessibilityIdentifier("settings.journalArchive")
      } header: {
        MemoraFormHeader {
          Text("ジャーナル")
        }
      }
    }
  }

  @ViewBuilder
  private var askAIMemorySections: some View {
    Section {
      MemoraMenuLink { SkillsView() } label: { SettingsLabel("スキル", icon: .docRichtext) }
      MemoraMenuLink { AIMemoryView() } label: { SettingsLabel("記憶", icon: .noteText) }
    }
  }

  @ViewBuilder
  private var aboutSections: some View {
    Section {
      MemoraMenuLink(dividerLeadingInset: 0) {
        SettingsNotesView()
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(FolderIcon.bookOpen.assetName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: 22, height: 22)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          Text("ヘルプ")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
      }
      .memoraEnter()

      Button {
        showsSupportNotice = true
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .chatBubble, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          Text("サポートに連絡する")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraDisclosureArrow()
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .memoraEnter()
    }

    Section {
      MemoraMenuLink(dividerLeadingInset: 0) {
        LegalDocumentView(document: .terms)
      } label: {
        Text("利用規約")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .memoraEnter()

      MemoraMenuLink(dividerLeadingInset: 0) {
        LegalDocumentView(document: .privacy)
      } label: {
        Text("プライバシーポリシー")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .memoraEnter()

      MemoraMenuLink(dividerLeadingInset: 0) {
        OpenSourceLicensesView()
      } label: {
        Text("使っている部品とライセンス")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      .accessibilityIdentifier("settings.openSourceLicenses.open")
      .memoraEnter()
    } header: {
      MemoraFormHeader {
        Text("規約")
      }
    }

    Section {
      Button {
        summarySampleFailure = nil
        if model.openSummarizedAudioSample() {
          closeSettings()
        } else {
          summarySampleFailure = "見本を開けませんでした"
        }
      } label: {
        MemoraMenuRowContent {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .play, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("見本のノートを見る")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
      .memoraEnter()
      if let summarySampleFailure {
        Text(summarySampleFailure)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
          .accessibilityIdentifier("summary.sample.failure")
      }

      Button {
        showsWhatsNew = true
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .wandAndStars, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraIconMetrics.slot)
            .accessibilityHidden(true)
          Text("新しくなったこと")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .memoraEnter()
    } footer: {
      MemoraFormFooter {
      HStack(spacing: MemoraSpacing.xs) {
        Text("Memora")
        Text(marketingVersion)
      }
 .frame(maxWidth: .infinity)
 .accessibilityElement(children: .combine)
 .memoraEnter()

      }
    }
  }

  private var marketingVersion: String {
    Bundle.main.appVersion.split(separator: " ").first.map(String.init) ?? "1.0"
  }

  @ViewBuilder
  private var diagnosticsSections: some View {
    Section {
      MemoraMenuLink {
        AudioDiagnosticsView()
      } label: {
        SettingsLabel("音声処理の計測", icon: .stopwatchFill)
      }
    } header: { MemoraFormHeader { Text("音声の計測") } }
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
    } header: { MemoraFormHeader { Text("ナビゲーション") } }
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
    } header: { MemoraFormHeader { Text("表示と動作") } }
    #if DEBUG
    Section {
      Button("デモデータに置き換える", icon: .arrowClockwise, role: .destructive) {
        confirmsDemoReplacement = true
      }
      .disabled(model.currentTeamID != nil || model.isRestoring || model.isStoreProtected)

      Button("表示用サンプルを削除", icon: .tray, role: .destructive) {
        isDeleteConfirmationPresented = true
      }
    } header: { MemoraFormHeader { Text("開発用のデータ操作") } }
    #endif
  }
}
