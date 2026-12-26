import SwiftUI

/// The opaque cover shown while Memora is locked. It shows the app's mark and a
/// button that asks for Face ID (or the passcode).
struct LockScreenView: View {
  var onUnlock: () -> Void
  var authenticationMessage: String? = nil
  var isAuthenticating = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var celebration = AppUnlockCelebration.shared
  @State private var showsFace = false
  @State private var brightened = false

  var body: some View {
    let celebrating = celebration.isCelebrating && !reduceMotion
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      Rectangle()
        .fill(MemoraPalette.card)
        .ignoresSafeArea()
        .opacity(brightened ? 1 : 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: brightened)

      if celebrating || showsFace {
        MemoraFaceView(face: .loops, size: 120)
          .scaleEffect(showsFace ? 1 : 0.6)
          .opacity(showsFace ? 1 : 0)
          .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35), value: showsFace)
          .accessibilityHidden(true)
      }

      VStack(spacing: 0) {
        Spacer(minLength: MemoraSpacing.section)

        VStack(spacing: MemoraSpacing.md) {
          MemoraLivingIllustration(illustration: .lock)
            .frame(maxWidth: 232)
            .scaleEffect(celebrating ? 0.8 : 1)
            .opacity(celebrating ? 0 : 1)
            .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)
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
        .opacity(celebrating ? 0 : 1)
        .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)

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
      .opacity(celebrating ? 0 : 1)
      .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)
      .padding(.horizontal, MemoraSpacing.section)
      .padding(.bottom, MemoraSpacing.xxl)
      .frame(maxWidth: 360)
    }
    .memoraScreenEntrance()
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Memoraはロック中です")
    .onChange(of: celebration.generation) { _, _ in
      guard !reduceMotion else { return }
      showsFace = false
      brightened = false
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled, celebration.isCelebrating else { return }
        showsFace = true
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled, celebration.isCelebrating else { return }
        brightened = true
      }
    }
  }
}
