import SwiftUI

struct TaskDocumentPicker: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Binding var selection: [UUID]
  @State private var query = ""

  var body: some View {
    let matches = model.documents.filter { CollectionSearch.matches(query, fields: [$0.displayTitle, $0.markdown]
      + $0.slides.flatMap { [$0.title, $0.notes] + $0.bullets }) }
    NavigationStack {
      MemoraList {
        ForEach(matches) { document in
          Toggle(document.displayTitle, isOn: Binding {
            selection.contains(document.id)
          } set: { selected in
            selection.removeAll { $0 == document.id }
            if selected { selection.append(document.id) }
          })
        }
      }
      .overlay {
        if model.documents.isEmpty {
          MemoraEmptyState(
            illustration: .sources,
            title: "成果物はありません",
            message: "成果物を作ると、タスクに添付できます。"
          )
        } else if matches.isEmpty {
          MemoraEmptyState(
            illustration: .search,
            title: "見つかりません",
            message: "題名や本文の一部で検索してください。"
          )
        }
      }
      .searchable(text: $query, prompt: "成果物を検索")
      .navigationTitle("成果物を添付")
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
    }
  }
}
