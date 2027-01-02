import SwiftUI

struct BackupRestorePasswordView: View {
  @Environment(\.dismiss) private var dismiss
  var onRestore: (String) -> Void
  @State private var password = ""
  @State private var errorMessage: String?

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          SecureField("パスワード", text: $password)
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("backup.restore.password")
          if let errorMessage {
            Text(errorMessage)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
          }
        } footer: {
          MemoraFormFooter {
            Text("このバックアップはパスワードで暗号化されています。パスワードが違う場合や壊れている場合は、保存データを変更せずに止まります。")
          }
        }
      }
      .navigationTitle("バックアップを復元")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("復元") {
            guard !password.isEmpty else {
              errorMessage = "パスワードを入力してください。"
              return
            }
            let value = password
            dismiss()
            onRestore(value)
          }
        }
      }
    }
  }
}
