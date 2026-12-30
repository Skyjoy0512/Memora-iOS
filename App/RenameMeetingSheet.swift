import SwiftUI

struct RenameMeetingSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meeting: Meeting
  @State private var title: String

  init(meeting: Meeting) {
    self.meeting = meeting
    _title = State(initialValue: meeting.editableBaseTitle)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        TextField("ノート名", text: $title)
      }
      .navigationTitle("名前を変更")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) {
            dismiss()
          }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") {
            model.renameMeeting(meeting.id, title: meeting.storedTitle(renamedTo: title))
            dismiss()
          }
          .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
    .presentationDetents([.medium])
  }
}
