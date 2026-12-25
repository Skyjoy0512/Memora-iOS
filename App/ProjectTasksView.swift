import SwiftUI

struct ProjectTasksView: View {
  @Environment(MemoraModel.self) private var model
  var projectID: UUID
  @State private var includeCompleted = false
  @State private var editingTask: MemoraTask?

  var body: some View {
    if let project = model.space(id: projectID) {
      let tasks = model.projectTasks(projectID: projectID, includeCompleted: includeCompleted)
      List {
        Section {
          ForEach(tasks) { task in
            ProjectTaskRow(task: task) { editingTask = task }
          }
        } header: {
          Text(project.name).textCase(nil)
        }
      }
      .listStyle(.plain).scrollContentBackground(.hidden)
      .background(MemoraPalette.background)
      .overlay {
        if tasks.isEmpty {
          ContentUnavailableView {
            Label { Text(includeCompleted ? "関連タスクはありません" : "未完了の関連タスクはありません") } icon: { Image(icon: .checkmarkSquare, size: 48) }
          }
        }
      }
      .navigationTitle("関連タスク").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: true) {
          Menu {
            Toggle("完了したタスクも表示", isOn: $includeCompleted)
          } label: {
            ToolbarActionLabel("表示", icon: .line3HorizontalDecrease)
          }
        }
      }
      .sheet(item: $editingTask) { task in TaskEditView(task: task) }
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .tracksRootTabScroll()
      .tint(MemoraPalette.textPrimary)
    } else {
      ContentUnavailableView {
        Label { Text("プロジェクトが見つかりません") } icon: { Image(icon: .folderBadgeQuestionmark, size: 48) }
      }
    }
  }
}
