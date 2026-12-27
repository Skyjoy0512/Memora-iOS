import SwiftUI

struct ProjectChatsView: View {
  @Environment(MemoraModel.self) private var model
  var projectID: UUID?
  @State private var query = ""
  @State private var isSearching = false

  var body: some View {
    let threads = model.projectChats.filter {
      (projectID == nil || $0.projectID == projectID) && (query.isEmpty || $0.title.localizedStandardContains(query))
    }.sorted { $0.updatedAt > $1.updatedAt }
    List { ForEach(threads) { thread in ProjectChatRow(thread: thread) } }
      .listStyle(.plain).scrollContentBackground(.hidden).background(MemoraPalette.background)
      .navigationTitle("チャット").navigationBarTitleDisplayMode(.inline)
      .memoraBackButton()
      .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "チャット名を検索")
      .toolbar {
        ToolbarActionItem(usesSystemBackground: true) {
          ToolbarIconButton("検索", icon: .magnifyingglass) { isSearching = true }
        }
        if let projectID {
          ToolbarActionGap()
          ToolbarActionItem(usesSystemBackground: true) {
            ToolbarIconButton("新しいチャット", icon: .squareAndPencil) {
              if let id = model.createProjectChat(projectID: projectID) { model.openProjectChat(id) }
            }
          }
        }
      }
      .overlay { if threads.isEmpty { MemoraEmptyState(illustration: .chat, title: "チャットはまだありません") } }
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .tracksRootTabScroll()
  }
}
