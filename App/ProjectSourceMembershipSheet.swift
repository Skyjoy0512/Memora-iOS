import SwiftUI

/// Adds or removes local project references for one physical source. The
/// original source and its files stay where they are; only membership changes.
struct ProjectSourceMembershipSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var sourceID: UUID
  @State private var workspaceID: String?
  @State private var workspaceGeneration: UUID?
  @State private var failure: String?
  @State private var isCreatingProject = false
  @State private var newProjectName = ""

  var body: some View {
    NavigationStack {
      MemoraList {
        if let failure {
          Section {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        if let source = model.source(id: sourceID) {
          Section {
            if !canEditMembership {
              Text(workspaceFailureMessage)
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textSecondary)
            } else {
              Button("新しいフォルダを作成", icon: .folderBadgePlus) {
                newProjectName = ""
                isCreatingProject = true
              }
              .disabled(!canEditMembership)
              ForEach(model.spaces) { project in
                projectRow(project, source: source)
              }
            }
          } footer: {
            MemoraFormFooter {
              Text("選んだフォルダの所属だけを変更します。資料をコピー・削除せず、元の保存先を外してもライブラリと他の参照は残ります。")
            }
          }
        } else {
          Section {
            MemoraEmptyState(illustration: .sources, title: "資料が見つかりません")
          }
        }
      }
      .navigationTitle("ワークスペースに追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .onAppear {
        guard workspaceGeneration == nil else { return }
        workspaceID = model.currentTeamID
        workspaceGeneration = model.aiWorkspaceGeneration
      }
      .alert("新しいフォルダ", isPresented: $isCreatingProject) {
        TextField("フォルダ名", text: $newProjectName)
        Button("作成") { createProjectAndLink() }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("この資料を追加するフォルダを名前だけで作成します。")
      }
    }
    .presentationDetents([.medium, .large])
  }

  private var canEditMembership: Bool {
    guard let workspaceGeneration else { return false }
    return workspaceID == nil
      && model.currentTeamID == nil
      && model.aiWorkspaceGeneration == workspaceGeneration
      && !model.isRestoring
      && !model.isStoreProtected
  }

  private var workspaceFailureMessage: String {
    if model.currentTeamID != nil {
      return "チームのワークスペースでは、ローカルのフォルダ所属を変更できません。"
    }
    if model.isRestoring {
      return "バックアップを復元しています。完了してから、もう一度お試しください。"
    }
    if model.isStoreProtected {
      return model.storeProtectedMessage
    }
    return "ワークスペースが変更されました。画面を開き直してください。"
  }

  private func projectRow(_ project: MemoraSpace, source: ProjectSource) -> some View {
    let isMember = source.referencesProject(project.id)
    return Button {
      toggle(project.id)
    } label: {
      HStack(spacing: 12) {
        Image(icon: project.icon)
          .frame(width: 24)
          .foregroundStyle(.primary)
        VStack(alignment: .leading, spacing: 2) {
          Text(project.name)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
          if source.projectID == project.id {
            Text("元の保存先")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          } else if isMember {
            Text("追加先")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        }
        Spacer(minLength: 0)
        if isMember {
          Image(icon: .checkmark)
            .foregroundStyle(.primary)
            .accessibilityHidden(true)
        }
      }
      .frame(maxWidth: .infinity, minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!canEditMembership)
    .accessibilityAddTraits(isMember ? [.isSelected] : [])
    .accessibilityHint(isMember ? "このフォルダの所属だけを外します。資料は削除しません。" : "このフォルダに追加します。")
  }

  private func createProjectAndLink() {
    failure = nil
    guard canEditMembership else {
      failure = workspaceFailureMessage
      InteractionFeedback.shared.send(.error)
      return
    }
    let name = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else {
      failure = "フォルダ名を入力してください。"
      return
    }
    guard let projectID = model.createProjectAndLinkSource(name: name, sourceID: sourceID) else {
      failure = model.persistenceFailureMessage?.isEmpty == false
        ? model.persistenceFailureMessage
        : "フォルダを作成できませんでした。保存先を確認して、もう一度お試しください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    model.noteProjectUsed(projectID)
  }

  private func toggle(_ projectID: UUID) {    failure = nil
    guard let source = model.source(id: sourceID) else {
      failure = "資料が見つかりません。画面を開き直してください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    guard canEditMembership else {
      failure = workspaceFailureMessage
      InteractionFeedback.shared.send(.error)
      return
    }
    let isAdding = !source.referencesProject(projectID)
    let succeeded = isAdding
      ? model.linkProjectSource(sourceID, to: projectID)
      : model.unlinkProjectSource(sourceID, from: projectID)
    guard succeeded else {
      if !canEditMembership {
        failure = workspaceFailureMessage
      } else if model.space(id: projectID) == nil {
        failure = "フォルダが見つかりません。画面を開き直してください。"
      } else if isAdding, (source.additionalProjectIDs?.count ?? 0) >= 32 {
        failure = "追加できるフォルダは32件までです。"
      } else if let message = model.persistenceFailureMessage, !message.isEmpty {
        failure = message
      } else {
        failure = isAdding
          ? "フォルダに追加できませんでした。保存先を確認して、もう一度お試しください。"
          : "フォルダから外せませんでした。保存先を確認して、もう一度お試しください。"
      }
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
  }
}
