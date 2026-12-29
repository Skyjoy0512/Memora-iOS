import SwiftUI

/// Joins a team with the invite code a member sent.
struct TeamJoinSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var code = ""
  @State private var isWorking = false
  @State private var errorMessage: String?
  @FocusState private var isCodeFocused: Bool

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          MemoraSetupHeader(illustration: .letter, title: "チームに参加",
                            message: "チームのメンバーから届いた招待コードを入力します。")
            .listRowBackground(MemoraToneFill(tone: .suna))
            .listRowSeparator(.hidden)
        }
        Section {
          TextField("招待コード", text: $code)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused($isCodeFocused)
            .submitLabel(.join)
            .onSubmit(join)
        } footer: {
          MemoraFormFooter {
          Text("参加すると、チームのファイルをこのiPhoneでも見て編集できます。")

          }
        }

        if let errorMessage {
          Section {
            Label(errorMessage, icon: .exclamationmarkTriangle)
              .foregroundStyle(.secondary)
          }
        }
      }
      .navigationTitle("チームに参加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          if isWorking {
            MemoraSpinner()
          } else {
            MinutesConfirmButton("参加", action: join)
              .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }
        }
      }
      .onAppear { isCodeFocused = true }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .memoraScreenEntrance()
  }

  private func join() {
    guard !isWorking else { return }
    isWorking = true
    errorMessage = nil
    Task {
      do {
        try await model.joinTeam(inviteCode: code)
        dismiss()
      } catch {
        errorMessage = error.memoraUserMessage
      }
      isWorking = false
    }
  }
}
