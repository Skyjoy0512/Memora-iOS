import SwiftUI

/// Settings is one link per destination; leaf switches and permissions stay on
/// the destination screens. Right-hand values come only from already-loaded
/// local state, so opening Settings never starts an aggregation or network call.
struct SettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @AppStorage("memora.transcriptionLanguage") private var transcriptionLanguage = RecognitionLanguage.japanese
  @AppStorage("memora.appLock") private var appLockEnabled = false
  @AppStorage("memora.appearance") private var appearance = AppearancePreference.migrate()
  @State private var showsProfile = false
  var showsCloseButton = true

  var body: some View {
    @Bindable var model = model
    let groups = SettingsCategory.groups.map { group in
      (group, SettingsCategory.allCases.filter { $0.group == group })
    }
    NavigationStack(path: $model.settingsPath) {
      MemoraForm {
        Section {
          Button {
            showsProfile = true
          } label: {
            profileRow
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityIdentifier("settings.profile")
          .memoraEnter()
          .listRowBackground(MemoraToneFill(tone: .suna))
        }
        ForEach(groups, id: \.0) { group, categories in
          Section {
            ForEach(categories) { category in
              MemoraMenuValueLink(value: SettingsRoute.category(category)) {
                if let value = value(for: category) {
                  SettingsValue(title: category.title, value: value, icon: category.icon)
                } else {
                  SettingsLabel(category.title, icon: category.icon)
                }
              }
              .accessibilityIdentifier("settings.category.\(category.rawValue)")
              .memoraEnter()
            }
          } header: {
            MemoraFormHeader {
              Text(LocalizedStringKey(group))
 .memoraEnter()
            }
          }
        }
      }
      .memoraSettingsPage("設定")
      .navigationDestination(isPresented: $showsProfile) {
        ProfileEditorView()
      }
      .navigationDestination(for: SettingsRoute.self) { route in
        switch route {
        case .category(let category):
          SettingsCategoryView(category: category) {
            if showsCloseButton { dismiss() }
          }
        case .backup:
          SettingsBackupView()
        }
      }
      .toolbar {
        if showsCloseButton {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
            ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
          }
        }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .accessibilityIdentifier("settings")
  }

  @ViewBuilder
  private var profileRow: some View {
    let avatar = ProfileAvatar(profile: model.profile, size: 46)
    let title = Text("プロフィール")
      .font(MemoraTypography.body)
      .foregroundStyle(MemoraPalette.textPrimary)
    let name = Text(profileName)
      .font(MemoraTypography.metadata)
      .foregroundStyle(.memoraQuiet)
    HStack(spacing: MemoraSpacing.md) {
      avatar
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        title
        name
      }
      Spacer(minLength: MemoraSpacing.sm)
      MemoraDisclosureArrow()
    }
    .padding(.vertical, MemoraSpacing.xs)
    .memoraToneContents(.suna)
    .memoraFormRow()
    .accessibilityElement(children: .combine)
    .accessibilityLabel("プロフィール、\(profileName)")
  }

  private func value(for category: SettingsCategory) -> String? {
    switch category {
    case .transcription:
      return transcriptionLanguage.label
    case .voice:
      return nil
    case .recorderDevice:
      return model.omiPairingManager.state.shortLabel
    case .aiModel:
      if let selected = model.registeredLLMs.selectedModel { return selected.name }
      switch model.aiEngine {
      case .automatic: return "自動"
      case .cloud: return model.aiProvider.label
      default: return model.aiEngine.shortLabel
      }
    case .summaryStyle:
      let needsAction = model.jobStatusRows.filter(\.needsUserAction).count
      return needsAction > 0 ? "要確認 \(needsAction)件" : nil
    case .askAIMemory:
      return model.isAIMemoryEnabled ? "\(model.aiMemories.count)件" : "オフ"
    case .integrations:
      let connected = IntegrationCatalog.services.filter { model.integrationHasConnection($0.id) }.count
      return "\(connected)件"
    case .workspace:
      return model.currentWorkspace.title
    case .appearance:
      return appearance.shortLabel
    case .privacy:
      return appLockEnabled ? "オン" : "オフ"
    case .data:
      return nil
    case .recentlyDeleted:
      let count = model.trashedRecords.count + model.trashedLifeLogEntries.count
      return count == 0 ? "なし" : "\(count)件"
    case .about:
      return nil
    #if DEBUG
    case .diagnostics:
      return nil
    #endif
    }
  }

  private var profileName: String {
    let name = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !name.isEmpty { return name }
    if let accountName = model.account?.displayName, !accountName.isEmpty { return accountName }
    return "名前は未設定"
  }
}
