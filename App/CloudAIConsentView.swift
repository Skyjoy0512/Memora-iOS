import SwiftUI

/// The one-time confirmation before content leaves the iPhone for a cloud AI
/// company. It always names the company, what is sent, what is not sent, and
/// where the permission can be revoked later.
struct CloudAIConsentView: View {
  let request: CloudAIConsentRequest
  let onDecision: (Bool) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("\(request.company.displayName)へ送る前に確認します")
              .font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityAddTraits(.isHeader)
            Text("\(request.entry.label)で、次の内容を\(request.company.displayName)へ送ります。同意するまで送信しません。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          consentBlock(title: "送るもの", items: request.content.sent, symbol: .arrowUpRight,
                       emphasized: true)
          consentBlock(title: "送らないもの", items: request.content.notSent, symbol: .lockShield,
                       emphasized: false)

          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text("変更する場所")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
            Text("あとから「設定 › このiPhone › ロックと外部送信」で取り消せます。取り消すと、この会社へは送信しません。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .padding(MemoraSpacing.lg)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.section)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .background(MemoraPalette.background)
      .safeAreaInset(edge: .bottom, spacing: 0) {
        actionBar
      }
      .navigationTitle("クラウドAIへの送信")
      .navigationBarTitleDisplayMode(.inline)
    }
    .accessibilityIdentifier("cloudConsent.sheet")
  }

  @ViewBuilder
  private func consentBlock(title: String, items: [String], symbol: MemoraIcon,
                            emphasized: Bool) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        Image(icon: symbol, size: 18)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 24, height: 24)
          .accessibilityHidden(true)
        Text(title)
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(items, id: \.self) { item in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Circle()
              .fill(emphasized ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
              .frame(width: 5, height: 5)
              .accessibilityHidden(true)
            Text(item)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .padding(.leading, MemoraSpacing.xs)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  private var actionBar: some View {
    VStack(spacing: MemoraSpacing.sm) {
      Button("同意して使う") {
        InteractionFeedback.shared.send(.tap)
        onDecision(true)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .frame(maxWidth: .infinity)
      .accessibilityIdentifier("cloudConsent.agree")

      Button("やめる") {
        InteractionFeedback.shared.send(.selection)
        onDecision(false)
      }
      .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
      .frame(maxWidth: .infinity)
      .accessibilityIdentifier("cloudConsent.cancel")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.top, MemoraSpacing.md)
    .padding(.bottom, MemoraSpacing.sm)
    .background(MemoraPalette.background.ignoresSafeArea(edges: .bottom))
  }
}
