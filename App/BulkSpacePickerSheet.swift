import SwiftUI

/// Files several records under one project at once, or under none.
struct BulkSpacePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meetingIDs: Set<UUID>
  /// Called after the move lands, so the caller can leave selection mode.
  var onMove: () -> Void
  @State private var isCreatingProject = false
  @State private var newProjectName = ""
  @State private var pendingDestination: UUID?
  @State private var isChangeConfirmationPresented = false

  var body: some View {
    NavigationStack {
      MemoraList {
        if let message = model.persistenceFailureMessage {
          Section {
            Label(message, icon: .exclamationmarkTriangle)
              .foregroundStyle(.red)
          }
        }
        Section {
          Button("新しいプロジェクトを作成", icon: .folderBadgePlus) {
            newProjectName = ""
            isCreatingProject = true
          }
          row(title: "未分類", symbol: .tray, isSelected: isCurrentDestination(nil)) {
            move(to: nil)
          }

          ForEach(model.spaces) { space in
            row(title: space.name, symbol: space.icon, isSelected: isCurrentDestination(space.id)) {
              move(to: space.id)
            }
          }
        } footer: {
          Text("\(meetingIDs.count)件の所属先を変更します。")
        }
      }
      .navigationTitle(hasOtherProjectSelection ? "プロジェクトを変更" : "プロジェクトに追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
      }
      .confirmationDialog("所属するプロジェクトを変更しますか？", isPresented: $isChangeConfirmationPresented, titleVisibility: .visible) {
        Button("変更", role: .destructive) {
          if let destination = pendingDestination { performMove(to: destination) }
          pendingDestination = nil
        }
        Button("キャンセル", role: .cancel) { pendingDestination = nil }
      } message: {
        Text("選んだ記録は、いまのプロジェクトから外れて新しいプロジェクトに移ります。記録とファイルは削除されません。")
      }
      .alert("新しいプロジェクト", isPresented: $isCreatingProject) {
        TextField("プロジェクト名", text: $newProjectName)
        Button("作成") { createProjectAndMove() }
        Button("キャンセル", role: .cancel) {}
      } message: {
        Text("選んだ\(meetingIDs.count)件を追加するプロジェクトを、名前だけで作成します。")
      }
    }
    .presentationDetents([.medium, .large])
  }

  /// The project every selected record shares, so the current one is marked.
  /// Mixed selections show none as chosen, so a tap moves all of them.
  private func isCurrentDestination(_ spaceID: UUID?) -> Bool {
    !meetingIDs.isEmpty && meetingIDs.allSatisfy { id in
      guard let meeting = model.meeting(id: id) else { return false }
      return meeting.spaceID == spaceID
    }
  }

  /// True while at least one selected record already belongs to a project, so
  /// the screen asks before changing its single membership.
  private var hasOtherProjectSelection: Bool {
    meetingIDs.contains { model.meeting(id: $0)?.spaceID != nil }
  }

  private func move(to spaceID: UUID?) {
    let changesProject = meetingIDs.contains { id in
      guard let current = model.meeting(id: id)?.spaceID else { return false }
      return current != spaceID
    }
    if changesProject {
      pendingDestination = spaceID
      isChangeConfirmationPresented = true
      return
    }
    performMove(to: spaceID)
  }

  private func performMove(to spaceID: UUID?) {
    guard model.moveMeetings(meetingIDs, to: spaceID) else {
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    onMove()
    dismiss()
  }

  private func createProjectAndMove() {
    let name = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, let projectID = model.addSpace(name: name),
          model.moveMeetings(meetingIDs, to: projectID) else {
      InteractionFeedback.shared.send(.error)
      return
    }
    model.noteProjectUsed(projectID)
    InteractionFeedback.shared.send(.success)
    onMove()
    dismiss()
  }

  private func row(
    title: String,
    symbol: MemoraIcon,
    isSelected: Bool,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(icon: symbol)
          .frame(width: 24)
          .foregroundStyle(.primary)

        Text(title)
          .foregroundStyle(.primary)

        Spacer()

        if isSelected {
          Image(icon: .checkmark)
            .foregroundStyle(.primary)
        }
      }
      .frame(maxWidth: .infinity, minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }
}
