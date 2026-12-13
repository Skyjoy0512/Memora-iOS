import SwiftUI

/// A single sign-in row. Apple, Google and e-mail have no service behind them
/// in this build, so a nil action stays disabled and says 準備中 instead of
/// creating a local account that looks connected.
struct AuthProviderButton: View {
  var provider: AuthProvider
  var action: (() -> Void)?

  var body: some View {
    Button { action?() } label: {
      HStack(spacing: 8) {
        providerIcon
        Text(provider.signInTitle)
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(.white)
        if action == nil {
          Text("準備中")
            .font(.system(size: 11))
            .foregroundStyle(.white.opacity(0.7))
        }
      }
      .frame(maxWidth: .infinity, minHeight: 52)
      .background(Color.white.opacity(0.14), in: Capsule())
      .overlay {
        Capsule().stroke(Color(red: 0.31, green: 0.31, blue: 0.32), lineWidth: 1)
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .disabled(action == nil)
    .accessibilityHint(action == nil ? "このサインインはまだ接続されていません" : "")
  }

  @ViewBuilder private var providerIcon: some View {
    switch provider {
    case .google:
      Image("account.google").renderingMode(.original).resizable().scaledToFit()
        .frame(width: 18, height: 18)
        .padding(2)
        .background(.white, in: Circle())
        .accessibilityHidden(true)
    case .apple:
      // Apple's unmodified sign-in mark is a brand identity, not an interface glyph.
      Image(systemName: "apple.logo").resizable().scaledToFit()
        .frame(width: 20, height: 24).foregroundStyle(.white).accessibilityHidden(true)
    case .email:
      Image(icon: .envelope, size: 20).foregroundStyle(.white).accessibilityHidden(true)
    case .chatGPT:
      // OpenAI's own mark is a brand identity, not an interface glyph.
      Image("chatgpt-mark").renderingMode(.original).resizable().scaledToFit()
        .frame(width: 20, height: 20).accessibilityHidden(true)
    }
  }
}
