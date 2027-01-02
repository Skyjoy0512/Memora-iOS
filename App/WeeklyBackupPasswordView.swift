import SwiftUI

struct WeeklyBackupPasswordView: View {
  @Environment(\.dismiss) private var dismiss
  var onChange: () -> Void = {}
  @State private var password = ""
  @State private var confirmation = ""
  @State private var errorMessage: String?
  @State private var hasPassword = false
  @State private var isRemoving = false

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          SecureField("新しいパスワード", text: $password)
            .textContentType(.newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          SecureField("新しいパスワード（確認）", text: $confirmation)
            .textContentType(.newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          if let errorMessage {
            Text(errorMessage)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
          }
        } header: {
          MemoraFormHeader {
            Text("自動バックアップのパスワード")
          }
        } footer: {
          MemoraFormFooter {
            Text("パスワードはこのiPhoneのロック解除中だけ読める場所に保存し、バックアップには書きません。パスワードを変えても、以前のバックアップには変更前のパスワードが必要です。忘れると復元できません。以前の暗号化していないバックアップは、入れ替わるまで書き出し先に残ります。自動では消しません。")
          }
        }

        if hasPassword {
          Section {
            Button("パスワードを削除", role: .destructive) {
              isRemoving = true
            }
          } footer: {
            MemoraFormFooter {
              Text("削除すると、次の自動バックアップは暗号化されなくなります。以前のバックアップには、そのときのパスワードが必要です。")
            }
          }
        }
      }
      .navigationTitle("自動バックアップのパスワード")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { save() }
        }
      }
      .confirmationDialog("パスワードを削除しますか？", isPresented: $isRemoving, titleVisibility: .visible) {
        Button("削除する", role: .destructive) {
          if WeeklyBackupService.savePassword(nil) {
            onChange()
            dismiss()
          } else {
            errorMessage = "パスワードを削除できませんでした。もう一度お試しください。"
          }
        }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("次の自動バックアップは暗号化されなくなります。以前のバックアップには、そのときのパスワードが必要です。")
      }
      .onAppear {
        if case .available = WeeklyBackupService.passwordState() { hasPassword = true }
      }
    }
  }

  private func save() {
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
    guard WeeklyBackupService.savePassword(password) else {
      errorMessage = "パスワードを保存できませんでした。もう一度お試しください。"
      return
    }
    errorMessage = nil
    onChange()
    dismiss()
  }
}
