import SwiftUI

/// The opaque cover shown while Memora is locked. It shows the app's mark and a
/// button that asks for Face ID (or the passcode).
struct LockScreenView: View {
  var onUnlock: () -> Void
  var authenticationMessage: String? = nil
  var isAuthenticating = false

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()

      VStack(spacing: 20) {
        MemoraSetupHeader(illustration: .lock, title: "Memoraはロックされています",
                          message: "Face IDまたはパスコードで解除します。")

        if let authenticationMessage {
          Text(authenticationMessage)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }

        Button(action: onUnlock) {
          Label(isAuthenticating ? "認証しています…" : "ロックを解除", icon: .faceid)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle())
        .disabled(isAuthenticating)
      }
      .padding(MemoraSpacing.section)
      .frame(maxWidth: 360)
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Memoraはロックされています")
  }
}
