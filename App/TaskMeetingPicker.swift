import SwiftUI

struct TaskMeetingPicker: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Binding var selection: UUID?
  @State private var query = ""

  var body: some View {
    let matches = model.meetings.filter { CollectionSearch.matches(query, fields: [$0.displayTitle]) }
    NavigationStack {
      MemoraForm {
        Section {
          choice("なし", id: nil)
          ForEach(matches) { meeting in
            choice(meeting.displayTitle, id: meeting.id)
          }
          if !query.isEmpty && matches.isEmpty {
            MemoraEmptyNote("一致する会議はありません")
          }
        }
      }
      .searchable(text: $query, prompt: "会議名を検索")
      .navigationTitle("元の会議")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
  }

  private func choice(_ title: String, id: UUID?) -> some View {
    Button {
      selection = id
      dismiss()
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
        Spacer(minLength: MemoraSpacing.sm)
        if selection == id {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .accessibilityAddTraits(selection == id ? [.isSelected] : [])
  }
}
