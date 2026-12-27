import SwiftUI

struct ProjectChatRenameSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var thread: ProjectChatThread
  @State private var title: String

  init(thread: ProjectChatThread) {
    self.thread = thread
    _title = State(initialValue: thread.title)
  }

  var body: some View {
    NavigationStack {
      MemoraForm { TextField("チャット名", text: $title) }
        .navigationTitle("名前を変更").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) { ToolbarIconButton("やめる", icon: .xmark) { dismiss() } }
          ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
            MinutesConfirmButton("保存") {
              if model.renameProjectChat(thread.id, title: title) { dismiss() }
            }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }
        }
    }
  }
}
