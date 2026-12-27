import SwiftUI

struct TaskAssigneeFields: View {
  var people: [Person]
  @Binding var name: String
  @Binding var personID: UUID?
  @Binding var ownedByMe: Bool

  var body: some View {
    let options = PersonSelectionOption.options(people)
    let selected = people.first { $0.id == personID }
    Group {
      Toggle("自分のタスク", isOn: $ownedByMe)
      if !ownedByMe {
        if !options.isEmpty || personID != nil {
          let choices = [MemoraMenuPickerOption<UUID?>(value: nil, title: "人物を指定しない")]
            + options.map { MemoraMenuPickerOption<UUID?>(value: $0.id, title: $0.label) }
            + (personID != nil && selected == nil
              ? [MemoraMenuPickerOption<UUID?>(value: personID,
                  title: "削除された人物（\(personID!.uuidString.prefix(8))）")]
              : [])
          MemoraMenuPicker(
            title: "担当する人物",
            selection: $personID,
            options: choices,
            identifier: "task.assignee.person")
        }
        if personID == nil {
          TextField("担当名（任意・本人未確認）", text: $name)
        } else if selected == nil {
          Text("以前の人物とのつながりは残っています。必要なら、人物を選び直すか、指定を外してください。")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
    }
    .onChange(of: personID) { _, id in
      if let person = people.first(where: { $0.id == id }) { name = person.name }
    }
    .onChange(of: ownedByMe) { _, owns in if owns { personID = nil } }
  }
}
