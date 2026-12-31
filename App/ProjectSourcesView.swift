import SwiftUI

struct ProjectSourcesView: View {
  @Environment(MemoraModel.self) private var model
  var projectID: UUID?
  var zoomNamespace: Namespace.ID?
  @State private var query = ""
  @State private var isSearching = false
  @State private var matchingSourceIDs: Set<UUID> = []
  @State private var completedQuery = ""

  var body: some View {
    let request = model.sourceSearchRequest(for: query)
    let items = model.workspaceItems(projectID: projectID).filter { item in
      if !CollectionSearch.hasQuery(query) { return true }
      switch item {
      case .source(let source):
        return CollectionSearch.matches(query, fields: [source.title, source.summary ?? ""]) ||
          matchingSourceIDs.contains(source.id)
      case .recording(let record): return CollectionSearch.matches(query, fields: [model.searchText(for: record)])
      case .document(let document): return CollectionSearch.matches(query, fields: [document.displayTitle, document.plainText])
      }
    }
    List {
      ForEach(items) { item in
        ProjectWorkspaceRow(item: item, zoomNamespace: zoomNamespace)
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets(top: 8, leading: ProjectLayout.horizontalInset,
            bottom: 8, trailing: ProjectLayout.horizontalInset))
      }
    }
    .listStyle(.plain).scrollContentBackground(.hidden)
    .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
    .tracksRootTabScroll()
    .background(MemoraPalette.background)
    .navigationTitle("資料").navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "資料を検索")
    .task(id: request) {
      matchingSourceIDs = []
      completedQuery = ""
      guard request.hasQuery, request.hasSources else { return }
      let value = request.query
      let matches = await model.matchingSourceIDs(query: value, projectID: projectID, scoped: projectID != nil) { partial in
        guard !Task.isCancelled, query == value else { return }
        matchingSourceIDs = partial
      }
      guard !Task.isCancelled, query == value,
            model.sourceSearchRequest(for: value) == request else { return }
      matchingSourceIDs = matches; completedQuery = value
    }
    .overlay {
      if items.isEmpty {
        if CollectionSearch.hasQuery(query), completedQuery != query {
          MemoraLoadingLabel(label: "検索しています")
        } else {
          MemoraEmptyState(
            illustration: query.isEmpty ? .sources : .search,
            title: query.isEmpty ? "資料はまだありません" : "見つかりません"
          )
        }
      }
    }
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false) {
        ToolbarIconButton("検索", icon: .magnifyingglass) { isSearching = true }
      }
      ToolbarActionItem(usesSystemBackground: false) {
        ToolbarIconButton("資料を追加", icon: .paperclip) {
          model.sourceAddProjectID = projectID
          model.isSourceAddPresented = true
        }
      }
    }
    .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
  }
}
