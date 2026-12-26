import SwiftUI

/// A single sign-in row. A nil action means the provider is unavailable in this
/// build, so it stays disabled and says 準備中 instead of creating a local
/// account that looks connected.
struct AuthProviderButton: View {
  var provider: AuthProvider
  var action: (() -> Void)?

  var body: some View {
    Button { action?() } label: {
      HStack(spacing: MemoraSpacing.sm) {
        providerIcon
        Text(provider.signInTitle)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(.white)
        if action == nil {
          Text("準備中")
            .font(MemoraTypography.metadata.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.xxs)
            .background(.white.opacity(0.18), in: Capsule())
        }
      }
      .frame(maxWidth: .infinity, minHeight: 52)
      .background(.white.opacity(0.14), in: Capsule())
      .overlay {
        Capsule().stroke(.white.opacity(0.22), lineWidth: 1)
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .disabled(action == nil)
    .accessibilityHint(action == nil ? "このサインインは現在利用できません" : "")
  }

  @ViewBuilder private var providerIcon: some View {
    switch provider {
    case .google:
      Image("account.google").renderingMode(.original).resizable().scaledToFit()
        .frame(width: 18, height: 18)
        .padding(MemoraSpacing.xxs)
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
