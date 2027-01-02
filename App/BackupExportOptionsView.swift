import SwiftUI

struct BackupExportOptionsView: View {
  @Environment(\.dismiss) private var dismiss
  var isRecovery = false
  var onExport: (String?) -> Void
  @State private var password = ""
  @State private var confirmation = ""
  @State private var errorMessage: String?
  @State private var isUnencryptedConfirmationPresented = false

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          SecureField("パスワード", text: $password)
            .textContentType(.newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("backup.export.password")
          SecureField("パスワード（確認）", text: $confirmation)
            .textContentType(.newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("backup.export.confirmation")
          if let errorMessage {
            Text(errorMessage)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
          }
        } header: {
          MemoraFormHeader {
            Text("パスワードで暗号化")
          }
        } footer: {
          MemoraFormFooter {
            Text("確認のため2回入力してください。パスワードを忘れると、このバックアップは復元できません。パスワードはMemoraに保存されません。")
          }
        }

        Section {
          Button("暗号化して書き出す") {
            exportEncrypted()
          }
          .buttonStyle(MemoraButtonStyle(height: 44))
          .accessibilityIdentifier("backup.export.encrypted")

          Button("暗号化しないで書き出す") {
            isUnencryptedConfirmationPresented = true
          }
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
          .accessibilityIdentifier("backup.export.unencrypted")
        } footer: {
          MemoraFormFooter {
            Text("暗号化しない書き出しは、確認した場合だけ行えます。\(isRecovery ? "読み取れた記録だけを含みます。" : "")")
          }
        }
      }
      .navigationTitle("バックアップを書き出す")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
      .confirmationDialog("暗号化せずに書き出しますか？",
                          isPresented: $isUnencryptedConfirmationPresented,
                          titleVisibility: .visible) {
        Button("暗号化しないで書き出す", role: .destructive) {
          onExport(nil)
          dismiss()
        }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("パスワードで暗号化しないため、バックアップの題名や本文がそのまま保存されます。")
      }
    }
  }

  private func exportEncrypted() {
    guard !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      errorMessage = "パスワードを入力してください。"
      return
    }
    guard BackupEncryption.isAcceptableNewPassword(password) else {
      errorMessage = "パスワードは8文字以上にしてください。"
      return
    }
    guard BackupEncryption.normalizedPassword(password) == BackupEncryption.normalizedPassword(confirmation) else {
      errorMessage = "パスワードが一致しません。"
      return
    }
    errorMessage = nil
    onExport(password)
    dismiss()
  }
}
