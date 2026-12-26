import SwiftUI

/// The assignee editor reached from the 担当 row of a task. Reuses the
/// existing self / person / free-name controls so every stored case stays
/// available while the task card shows only the chosen face and name.
struct TaskAssigneeEditorView: View {
  @Environment(\.dismiss) private var dismiss
  var people: [Person]
  @Binding var name: String
  @Binding var personID: UUID?
  @Binding var ownedByMe: Bool

  var body: some View {
    NavigationStack {
      MemoraForm {
        TaskAssigneeFields(people: people, name: $name, personID: $personID, ownedByMe: $ownedByMe)
      }
      .navigationTitle("担当")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.medium, .large]))
    .memoraScreenEntrance()
  }
}
