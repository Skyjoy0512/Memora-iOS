import SwiftUI

struct SpaceDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var spaceID: UUID
  var zoomNamespace: Namespace.ID?
  @State private var selectedTab = ProjectWorkspaceTab.sources
  @State private var aiPrompt: ProjectAIPrompt?
  @State private var isRenaming = false
  @State private var isDeleting = false
  @State private var isAddingFiles = false
  @State private var createdPage: MemoraDocument?
  @State private var pageCreationFailed = false

  var body: some View {
    if let space = model.space(id: spaceID) {
      let chats = model.projectChats
        .filter { $0.projectID == spaceID }
        .sorted { $0.updatedAt > $1.updatedAt }
      let files = model.workspaceFiles(projectID: spaceID)
        .filter { if case .recording = $0 { true } else { false } }
      let documents = model.documents
        .filter { $0.spaceID == spaceID }
        .sorted { $0.updatedAt > $1.updatedAt }
      let sources = model.workspaceSources(projectID: spaceID)
      let photos = model.projectPhotos(projectID: spaceID)

      VStack(spacing: 0) {
        MemoraSectionPicker(items: ProjectWorkspaceTab.visibleOrder, selection: $selectedTab, title: \.title, compact: true)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.vertical, MemoraSpacing.sm)
          .accessibilityIdentifier("project.workspace.sections")
        Group {
          switch selectedTab {
          case .chat:
            if chats.isEmpty {
              workspaceEmpty(.chat) {
                if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
              }
            } else {
              workspaceScroll {
                ForEach(chats) { thread in
                  ProjectChatRow(thread: thread)
                    .padding(.vertical, MemoraSpacing.sm)
                }
              }
            }
          case .documents:
            if documents.isEmpty {
              workspaceEmpty(.documents, actionTitle: "新しいページ", actionIcon: .squareAndPencil) {
                createPage()
              }
            } else {
              workspaceScroll {
                ForEach(documents) { document in
                  ProjectWorkspaceRow(item: .document(document), zoomNamespace: zoomNamespace)
                    .padding(.vertical, MemoraSpacing.sm)
                }
              }
            }
          case .sources, .files, .images:
            workspaceScroll {
              workspaceSectionHeader("記録", count: files.count)
                .id("project.workspace.records")
              if files.isEmpty {
                workspaceEmptyContent(.files) {
                  Task { await model.startCapture(spaceID: spaceID) }
                }
              } else {
                ForEach(files) { item in
                  ProjectWorkspaceRow(item: item, zoomNamespace: zoomNamespace)
                    .padding(.vertical, MemoraSpacing.sm)
                    .id(item.id)
                }
              }
              workspaceSectionHeader("参考資料", count: sources.count)
                .id("project.workspace.sources")
              if sources.isEmpty {
                workspaceEmptyContent(.sources) { model.sourceAddProjectID = spaceID }
              } else {
                ForEach(sources) { item in
                  ProjectWorkspaceRow(item: item, zoomNamespace: zoomNamespace)
                    .padding(.vertical, MemoraSpacing.sm)
                    .id(item.id)
                }
              }
              if !photos.isEmpty {
                DisclosureGroup {
                  ProjectPhotoGrid(photos: photos)
                    .padding(.vertical, MemoraSpacing.sm)
                } label: {
                  workspaceSectionHeader("写真", count: photos.count)
                }
                .id("project.workspace.photos")
                .accessibilityIdentifier("project.workspace.photos")
                .transaction { transaction in
                  if reduceMotion { transaction.disablesAnimations = true }
                }
              }
            }
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .animation(reduceMotion ? nil : MemoraMotion.control, value: selectedTab)
      .background(MemoraPalette.background)
      .onAppear { model.noteProjectUsed(space.id) }
      .navigationTitle(space.name)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if selectedTab == .sources {
          ToolbarActionItem(usesSystemBackground: true) {
            ToolbarIconButton("参考資料を追加", icon: .paperclip) {
              model.sourceAddProjectID = spaceID
            }
            .accessibilityHint("このプロジェクトに保存します")
          }
        }
        if selectedTab == .documents {
          ToolbarActionItem(usesSystemBackground: true) {
            ToolbarIconButton("新しいページ", icon: .squareAndPencil) {
              createPage()
            }
            .disabled(!canCreatePage)
            .accessibilityHint("このプロジェクトに保存します")
          }
        }
        ToolbarActionItem(usesSystemBackground: true) {
          Menu {
            Button("新しいチャット", icon: .squareAndPencil) {
              if let id = model.createProjectChat(projectID: spaceID) { model.openProjectChat(id) }
            }
            .disabled(model.isRestoring || model.isStoreProtected)
            Button("既存記録を移動", icon: .folder) { isAddingFiles = true }
            Button("AIに資料を作ってもらう", icon: .sparkles) {
              aiPrompt = ProjectAIPrompt(
                id: "documents",
                question: "このプロジェクトの記録から資料を作って")
            }
            Button("未決事項を質問", icon: .sparkles) {
              aiPrompt = ProjectAIPrompt(
                id: "open-questions",
                question: "このプロジェクトでまだ決まっていないことは？")
            }
            NavigationLink("関連タスク", value: LibraryRoute.projectTasks(spaceID))
            Button("チームで共有", icon: .personBadgePlus) {
              Task { await model.shareSpaceWithTeam(space.id) }
            }
            Divider()
            Button("名前を変更", icon: .pencil) { isRenaming = true }
            Button("削除", icon: .trash, role: .destructive) { isDeleting = true }
          } label: {
            ToolbarActionLabel("その他", icon: .ellipsis)
          }
        }
      }
      .sheet(isPresented: $isAddingFiles) { ProjectFilePickerSheet(spaceID: spaceID) }
      .interactionFeedback(.tap, trigger: isAddingFiles) { _, presented in presented }
      .sheet(item: $createdPage) { page in
        DocumentEditSheet(document: page)
      }
      .sheet(item: $aiPrompt) { prompt in
        AIQuestionView(scope: .space(space.id), askingQuestion: prompt.question)
      }
      .sheet(isPresented: $isRenaming) { RenameSpaceSheet(space: space) }
      .alert("ページを保存できませんでした", isPresented: $pageCreationFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
      .confirmationDialog("このプロジェクトを削除しますか？", isPresented: $isDeleting, titleVisibility: .visible) {
        Button("削除", role: .destructive) {
          if model.deleteSpace(space.id) { dismiss() }
        }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("録音・資料・ソースとチャットは削除せず、所属を解除します。")
      }
    } else {
      ContentUnavailableView("プロジェクトが見つかりません", icon: .folderBadgeQuestionmark)
    }
  }

  /// One scrolling surface per section, with the same reading width as the composer.
  private func workspaceScroll<Rows: View>(@ViewBuilder rows: () -> Rows) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        rows()
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .scrollIndicators(.visible)
  }

  /// One section heading inside the consolidated Sources tab.
  private func workspaceSectionHeader(_ title: LocalizedStringKey, count: Int) -> some View {
    ProjectSectionHeader(title, count: count) { EmptyView() }
      .padding(.top, MemoraSpacing.md)
      .padding(.bottom, MemoraSpacing.xs)
  }

  /// The shared empty state without a nested scroll view, for sections that
  /// share the Sources scroll surface.
  private func workspaceEmptyContent(_ tab: ProjectWorkspaceTab,
                                     actionTitle: LocalizedStringKey? = nil,
                                     actionIcon: MemoraIcon? = nil,
                                     action: @escaping () -> Void) -> some View {
    MemoraEmptyState(
      icon: tab.emptyIcon,
      title: tab.emptyTitle,
      message: tab.emptyDescription,
      actionTitle: actionTitle ?? tab.emptyActionTitle,
      actionIcon: actionIcon ?? tab.emptyActionIcon,
      action: action
    )
  }

  private func workspaceEmpty(_ tab: ProjectWorkspaceTab,
                              actionTitle: LocalizedStringKey? = nil,
                              actionIcon: MemoraIcon? = nil,
                              action: @escaping () -> Void) -> some View {
    ScrollView {
      workspaceEmptyContent(tab, actionTitle: actionTitle, actionIcon: actionIcon, action: action)
        .padding(.top, MemoraSpacing.section)
        .padding(.bottom, model.bottomContentClearance)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var canCreatePage: Bool {
    model.currentTeamID == nil && !model.isStoreProtected
  }

  private func createPage() {
    guard let page = model.createPage(projectID: spaceID) else {
      pageCreationFailed = true
      return
    }
    createdPage = page
  }

}

/// One question the workspace hands to Ask AI, fixed before the sheet opens.
private struct ProjectAIPrompt: Identifiable {
  var id: String
  var question: String
}
