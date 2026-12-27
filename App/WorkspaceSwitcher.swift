import SwiftUI

/// One current workspace, selected directly from the visible list.
struct WorkspaceSwitcher: View {
  @Environment(MemoraModel.self) private var model
  var onCreateTeam: () -> Void
  var onJoinTeam: () -> Void

  private var teamsAvailable: Bool {
    !(model.teamBackend is UnconfiguredTeamBackend)
  }

  var body: some View {
    Section {
      ForEach(model.workspaces) { workspace in
        workspaceRow(workspace)
      }
    } header: {
      SettingsSectionTitle("使うワークスペース")
    }

    Section {
      VStack(spacing: MemoraSpacing.md) {
        MemoraLivingIllustration(illustration: .people, width: 180)
          .memoraEnter()
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text("チーム")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(MemoraPalette.selection, in: Capsule())
        }
        Text("同じ議事録を、みんなで見て直せるようになります。個人の記録は、チームに入りません。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
          .memoraEnter()
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, MemoraSpacing.lg)
      .memoraEnter()
    }

    Section {
      teamActionRow("チームを作る", enabled: teamsAvailable, action: onCreateTeam)
      MemoraRowDivider(leadingInset: 0, trailingInset: MemoraSpacing.lg)
      teamActionRow("招待コードで参加する", enabled: teamsAvailable, action: onJoinTeam)
    }
    .task { await model.refreshTeams() }
  }

  private func workspaceRow(_ workspace: Workspace) -> some View {
    let isSelected = model.currentWorkspace == workspace
    return Button {
      guard !isSelected else { return }
      InteractionFeedback.shared.send(.selection)
      model.selectWorkspace(workspace)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: workspace == .personal ? .person : .person3, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 44, height: 44)
          .background(MemoraPalette.selection,
                      in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(workspace.title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          Text(workspace == .personal ? "記録はこのiPhoneに置きます" : workspace.storageDescription)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: MemoraSpacing.sm)
        if isSelected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel(workspace.title)
    .accessibilityValue(isSelected ? "選択中、\(workspace == .personal ? "記録はこのiPhoneに置きます" : workspace.storageDescription)" : (workspace == .personal ? "記録はこのiPhoneに置きます" : workspace.storageDescription))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityIdentifier("workspace.option.\(workspace.id)")
    .memoraEnter()
  }

  private func teamActionRow(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      MemoraMenuRowContent {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(enabled ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .buttonStyle(MemoraRowButtonStyle())
    .disabled(!enabled)
    .accessibilityHint(enabled ? "" : "チームの作成と参加は、サービス接続後に利用できます。")
  }
}
