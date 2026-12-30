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
  @State private var showsCurtain = false
  @State private var curtainLifted = false

  var body: some View {
    let celebrating = celebration.isCelebrating && !reduceMotion
    ZStack {
      MemoraToneFill(tone: .suna).ignoresSafeArea()
      Rectangle()
        .fill(MemoraPalette.background)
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
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("ロックしています")
            .memoraCalmTitle(36)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
          Text("Face IDまたはパスコードで開きます。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
            .fixedSize(horizontal: false, vertical: true)
          MemoraLivingIllustration(illustration: .lock, width: 260)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
              MemoraTapDrawing(name: "swap-lock", size: 52, trigger: celebration.generation) {
                Color.clear
              }
            }
            .scaleEffect(celebrating ? 0.8 : 1)
            .opacity(celebrating ? 0 : 1)
            .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, MemoraSpacing.section)
        .memoraEnter()
        .opacity(celebrating ? 0 : 1)
        .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)

        Spacer(minLength: MemoraSpacing.section)

        if let authenticationMessage {
          Text(authenticationMessage)
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, MemoraSpacing.md)
        }

        Button(action: onUnlock) {
          Label(isAuthenticating ? "認証しています…" : "ロックを解除", icon: .faceid)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .disabled(isAuthenticating)
        .memoraEnter()
      }
      .opacity(celebrating ? 0 : 1)
      .animation(reduceMotion ? nil : .easeIn(duration: 0.15), value: celebrating)
      .padding(.horizontal, MemoraSpacing.xxl)
      .padding(.bottom, MemoraSpacing.xxl)
    }
    .overlay {
      if showsCurtain, !reduceMotion {
        GeometryReader { geometry in
          MemoraToneFill(tone: .suna)
            .frame(width: geometry.size.width, height: geometry.size.height + 140)
            .offset(y: curtainLifted ? -(geometry.size.height + 160) : 0)
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
    }
    .memoraToneContents(.suna)
    .memoraScreenEntrance()
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Memoraはロック中です")
    .onChange(of: celebration.generation) { _, _ in
      guard !reduceMotion else { return }
      showsFace = false
      brightened = false
      showsCurtain = true
      curtainLifted = false
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled, celebration.isCelebrating else { return }
        withAnimation(.timingCurve(0.5, 0.05, 0.2, 1, duration: 0.62)) {
          curtainLifted = true
        }
        try? await Task.sleep(for: .milliseconds(160))
        guard !Task.isCancelled, celebration.isCelebrating else { return }
        showsFace = true
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled, celebration.isCelebrating else { return }
        brightened = true
        try? await Task.sleep(for: .milliseconds(300))
        showsCurtain = false
        curtainLifted = false
      }
    }
  }
}
