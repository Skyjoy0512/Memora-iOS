import SwiftUI

struct BackupRestorePasswordView: View {
  @Environment(\.dismiss) private var dismiss
  var onRestore: @MainActor (String) async -> String?
  @State private var password = ""
  @State private var errorMessage: String?
  @State private var isWorking = false

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          SecureField("パスワード", text: $password)
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .disabled(isWorking)
            .accessibilityIdentifier("backup.restore.password")
          if isWorking {
            HStack(spacing: MemoraSpacing.sm) {
              MemoraSpinner()
              Text("復元しています…")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
          }
          if let errorMessage {
            Text(errorMessage)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
          }
        } footer: {
          MemoraFormFooter {
            Text("このバックアップはパスワードで暗号化されています。パスワードが違う場合は、フォルダを選び直さずに入力し直せます。保存データは変更されません。")
          }
        }
      }
      .navigationTitle("バックアップを復元")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
            .disabled(isWorking)
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("復元") {
            Task { await restore() }
          }
          .disabled(isWorking)
        }
      }
    }
  }

  @MainActor
  private func restore() async {
    guard !password.isEmpty else {
      errorMessage = "パスワードを入力してください。"
      return
    }
    isWorking = true
    errorMessage = nil
    let value = password
    let failure = await onRestore(value)
    isWorking = false
    if let failure {
      errorMessage = failure
    } else {
      dismiss()
    }
  }
}
