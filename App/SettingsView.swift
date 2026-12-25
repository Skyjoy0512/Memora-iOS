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
  var showsCloseButton = true

  var body: some View {
    @Bindable var model = model
    let groups = SettingsCategory.groups.map { group in
      (group, SettingsCategory.allCases.filter { $0.group == group })
    }
    NavigationStack(path: $model.settingsPath) {
      MemoraForm {
        Section {
          MemoraMenuLink(dividerLeadingInset: MemoraSpacing.touchTarget + MemoraSpacing.md) {
            ProfileEditorView()
          } label: {
            profileRow
          }
          .accessibilityIdentifier("settings.profile")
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
            }
          } header: {
            Text(group)
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityAddTraits(.isHeader)
          }
        }
      }
      .memoraSettingsPage("設定")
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
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .accessibilityIdentifier("settings")
  }

  @ViewBuilder
  private var profileRow: some View {
    let avatar = ProfileAvatar(profile: model.profile, size: 44)
    let title = Text("プロフィール")
      .font(MemoraTypography.body.weight(.medium))
      .foregroundStyle(MemoraPalette.textPrimary)
    let name = Text(profileName)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
    let value = Text(profileValue)
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .multilineTextAlignment(.trailing)
      .fixedSize(horizontal: false, vertical: true)
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        HStack(spacing: MemoraSpacing.md) {
          avatar
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            title
            name
          }
        }
        value.frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(.vertical, MemoraSpacing.xs)
      .frame(maxWidth: .infinity, alignment: .leading)
    } else {
      HStack(spacing: MemoraSpacing.md) {
        avatar
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          title
          name
        }
        Spacer(minLength: MemoraSpacing.sm)
        value
      }
      .padding(.vertical, MemoraSpacing.xs)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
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
      return model.registeredLLMs.selectedModel?.name
        ?? (model.aiEngine == .cloud ? model.aiProvider.label : model.aiEngine.label)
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
      return appearance.label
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

  private var profileValue: String {
    "\(model.isSignedIn ? "サインイン済み" : "このiPhoneのみ") · \(model.planName)"
  }

  private var profileName: String {
    let name = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    return name.isEmpty ? model.account?.displayName ?? "名前を設定" : name
  }
}
