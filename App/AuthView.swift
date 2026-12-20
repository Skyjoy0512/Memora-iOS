import SwiftUI

/// The account screen from the approved Figma frame. Memora still works without
/// an account; this screen only changes how the optional sign-in is presented.
/// Apple authentication stores the returned identity on this iPhone, but stays
/// disabled during development while `FeatureFlags.isAppleSignInEnabled` is
/// false so Personal Team device builds can run without the capability
/// entitlement. Before release, restore the entitlement and enable the flag
/// together. Google, email and ChatGPT are not connected; tapping one explains
/// that rather than creating an account with a placeholder.
struct AuthView: View {
  var showsClose = true

  @Environment(\.dismiss) private var dismiss
  @Environment(MemoraModel.self) private var model
  @State private var notice: String?
  @State private var legalDocument: LegalDocument?
  @State private var appleSignIn = AppleSignInService()
  @State private var isSigningIn = false

  var body: some View {
    ZStack(alignment: .topTrailing) {
      background
      brand
      bottomContent
      if showsClose {
        Button { dismiss() } label: {
          Image(icon: .xmark, size: 17)
            .foregroundStyle(.white)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, 52)
        .padding(.trailing, 12)
        .accessibilityLabel("閉じる")
        .accessibilityHint("アカウント画面を閉じます")
      }
    }
    .ignoresSafeArea()
    .overlay(alignment: .topLeading) {
      // Keep the on-device path visible even when the screen is presented
      // without the close X from Settings.
      localContinueButton
        .padding(.top, 52)
        .padding(.leading, 16)
    }
    .toolbar(showsClose ? .hidden : .visible, for: .navigationBar)
    .toolbarBackground(.hidden, for: .navigationBar)
    .toolbarColorScheme(.dark, for: .navigationBar)
    .alert("アカウント連携", isPresented: Binding(
      get: { notice != nil },
      set: { if !$0 { notice = nil } }
    )) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(notice ?? "")
    }
    .fullScreenCover(item: $legalDocument) { document in
      NavigationStack {
        LegalDocumentView(document: document)
      }
    }
  }

  private var background: some View {
    GeometryReader { proxy in
      ZStack(alignment: .bottom) {
        Image("LoginBackground")
          .resizable()
          .scaledToFill()
          .frame(width: proxy.size.width, height: proxy.size.height)
          .clipped()
          .blur(radius: 4)
          .overlay(Color.black.opacity(0.29))
        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
          .frame(height: 264)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .ignoresSafeArea()
    .accessibilityHidden(true)
  }

  private var brand: some View {
    GeometryReader { proxy in
      VStack(spacing: 12) {
        MemoraSymbol(width: MemoraBrandTokens.authSymbolWidth, style: .white)
        MemoraWordmark(width: 97, color: .white)
          .frame(height: 33, alignment: .top)
      }
      .frame(width: MemoraBrandTokens.authSymbolWidth)
      .position(x: proxy.size.width / 2, y: proxy.size.height / 2 - 30)
      .accessibilityElement(children: .combine)
      .accessibilityLabel("Memora")
    }
  }

  /// The local path stays available: the person can continue without an
  /// account and keep every record on this iPhone. The label is deliberately
  /// separate from the closing X so it is discoverable without hidden gestures.
  private var localContinueButton: some View {
    Button {
      dismiss()
    } label: {
      Text("このiPhoneで続ける")
        .fixedSize(horizontal: false, vertical: true)
    }
    .memoraFont(12, weight: .medium)
    .foregroundStyle(.white)
    .padding(.horizontal, 14)
    .padding(.vertical, 7)
    .frame(minWidth: 150, minHeight: 30)
    .background(.black.opacity(0.24), in: Capsule())
    .frame(minHeight: 44)
    .accessibilityIdentifier("auth.continueLocal")
    .accessibilityHint("アカウントを作らず、録音はこのiPhoneに保存されます。クラウドAIを設定した場合は、許可した内容を送信します。")
  }

  private var bottomContent: some View {
    VStack(spacing: 12) {
      VStack(spacing: 11) {
        AuthProviderButton(provider: .apple, action: appleSignInAction)
        AuthProviderButton(provider: .google) {
          notice = "Googleサインインはまだ接続されていません。今はこのiPhoneだけで使えます。"
        }
        #if DEBUG
        if FeatureFlags.isChatGPTSignInEnabled {
          AuthProviderButton(provider: .email)
          AuthProviderButton(provider: .chatGPT) {
            Task { await model.signInWithChatGPT() }
          }
        }
        #endif
      }
      .padding(.horizontal, 16)

      VStack(spacing: 4) {
        Text("続行することで以下に同意するものとします。")
          .memoraFont(10)
        HStack(spacing: 0) {
          legalButton("利用規約")
          Text("と")
            .memoraFont(10)
          legalButton("プライバシーポリシー")
        }
        .memoraFont(10)
      }
      .foregroundStyle(.white)
      .multilineTextAlignment(.center)
    }
    .frame(maxHeight: .infinity, alignment: .bottom)
    .padding(.bottom, 24)
  }

  /// Disabled while development builds omit the Sign in with Apple capability;
  /// a nil action keeps the approved row visible with its 準備中 state instead
  /// of starting an authorization request that cannot finish.
  private var appleSignInAction: (() -> Void)? {
    guard FeatureFlags.isAppleSignInEnabled else { return nil }
    return { Task { await signInWithApple() } }
  }

  private func signInWithApple() async {
    guard !isSigningIn else { return }
    isSigningIn = true
    defer { isSigningIn = false }
    do {
      let identity = try await appleSignIn.signIn()
      model.signInWithApple(identity)
      dismiss()
    } catch AppleSignInError.cancelled {
      // The person chose to stop; no error needs to cover the screen.
    } catch {
      notice = "Appleサインインを完了できませんでした。Sign in with AppleのCapability、Apple ID、通信状態を確認してください。\n\(error.localizedDescription)"
    }
  }

  private func legalButton(_ title: String) -> some View {
    Button(title) {
      legalDocument = title == "利用規約" ? .terms : .privacy
    }
    .memoraFont(10, weight: .bold)
    .underline()
    .foregroundStyle(.white)
    .buttonStyle(.plain)
    .accessibilityHint("ドラフトを開きます")
  }
}
