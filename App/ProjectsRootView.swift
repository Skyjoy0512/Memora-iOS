import SwiftUI

/// The Projects tab. It owns its own navigation stack, search and display
/// options, separate from the Library's list and stack.
struct ProjectsRootView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var query = ""
  @State private var isSearching = false
  @AppStorage("memora.projects.listOrder") private var projectOrder = ProjectListOrder.name
  @AppStorage("memora.projects.recentFirst") private var showsRecentProjects = false
  @State private var projectFilter = ProjectListFilter.all
  @Namespace private var zoomNamespace
  var onOpenSidebar: () -> Void

  var body: some View {
    @Bindable var model = model

    NavigationStack(path: $model.projectsPath) {
      ProjectsView(query: $query, isSearching: isSearching, zoomNamespace: zoomNamespace,
        order: projectOrder, recentFirst: showsRecentProjects, filter: $projectFilter)
        .memoraAppear()
        .background(MemoraPalette.background)
        .navigationTitle(model.projectsPath.isEmpty ? "プロジェクト" : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "プロジェクトを検索", selection: nil)
        .toolbar {
          if model.projectsPath.isEmpty {
            ToolbarActionItem(placement: .topBarLeading) {
              ToolbarIconButton("メニュー", icon: .line3Horizontal) { onOpenSidebar() }
            }
            ToolbarItem(placement: .topBarTrailing) {
              if !typeSize.isAccessibilitySize {
                ToolbarIconButton("プロジェクトを検索", icon: .magnifyingglass) { isSearching = true }
              }
            }
            ToolbarItem(placement: .topBarTrailing) {
              ToolbarIconButton("プロジェクトを作成", icon: .folderBadgePlus) {
                model.presentProjectCreation()
              }
              .disabled(model.isRestoring || model.isStoreProtected)
            }
            ToolbarItem(placement: .topBarTrailing) {
              projectOptionsMenu
            }
          }
        }
        .navigationDestination(for: LibraryRoute.self) { route in
          LibraryDestinationView(route: route, zoomNamespace: zoomNamespace)
        }
        .onChange(of: model.sidebarSearchRequest) { _, request in
          guard request != nil, model.selectedTab == .projects, !model.isToolsPresented,
                model.projectsPath.isEmpty else { return }
          isSearching = true
        }
        .onChange(of: model.selectedTab) { _, tab in
          guard tab != .projects else { return }
          isSearching = false
        }
    }
  }

  private var projectOptionsMenu: some View {
    Menu {
      Button("プロジェクトを作成", icon: .folder, action: model.presentProjectCreation)
        .disabled(model.isRestoring || model.isStoreProtected)
      if typeSize.isAccessibilitySize {
        Button("プロジェクトを検索", icon: .magnifyingglass) { isSearching = true }
      }
      Divider()
      Picker("表示", selection: $projectFilter) {
        ForEach(ProjectListFilter.allCases) { Text($0.title).tag($0) }
      }
      if projectFilter != .shared {
        Picker("並べ替え", selection: $projectOrder) {
          ForEach(ProjectListOrder.allCases) { Text($0.title).tag($0) }
        }
        Toggle("最近開いたものを先に", isOn: $showsRecentProjects)
      }
    } label: {
      Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .tint(MemoraPalette.textPrimary)
    .accessibilityLabel("プロジェクトの表示オプション")
    .accessibilityValue(projectOrder.title)
  }
}
