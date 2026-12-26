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

      VStack(spacing: 0) {
        Spacer(minLength: MemoraSpacing.section)

        VStack(spacing: MemoraSpacing.md) {
          MemoraLivingIllustration(illustration: .lock)
            .frame(maxWidth: 232)
          Text("Memoraはロック中です")
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
          Text("Face IDまたはパスコードで解除します")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .memoraEnter()

        Spacer(minLength: MemoraSpacing.section)

        if let authenticationMessage {
          Text(authenticationMessage)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, MemoraSpacing.md)
        }

        Button(action: onUnlock) {
          Label(isAuthenticating ? "認証しています…" : "ロックを解除", icon: .faceid)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 48))
        .disabled(isAuthenticating)
        .memoraEnter()
      }
      .padding(.horizontal, MemoraSpacing.section)
      .padding(.bottom, MemoraSpacing.xxl)
      .frame(maxWidth: 360)
    }
    .memoraScreenEntrance()
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Memoraはロック中です")
  }
}
