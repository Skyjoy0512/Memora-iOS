import SwiftUI

/// The one large card used for empty, setup and guide screens: a calm title at
/// the top left, one quiet line, the drawing at the bottom left and one action
/// at the bottom right. Its edges line up with the other cards on the screen.
struct MemoraTonePanel<Action: View>: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  /// nil draws a white card: something is missing or failed, and it is not one
  /// of the person's own things.
  var tone: MemoraTone?
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey?
  var minHeight: CGFloat = 300
  @ViewBuilder var action: () -> Action

  var body: some View {
    let isLarge = typeSize.isAccessibilitySize
    let card = VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(title)
        .memoraCalmTitle(28)
        .accessibilityAddTraits(.isHeader)
        .memoraTitleReveal()
      if let message {
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
          .lineSpacing(MemoraSpacing.xs)
          .memoraEnter()
      }
      Spacer(minLength: MemoraSpacing.lg)
      if isLarge {
        action()
      } else {
        HStack(alignment: .bottom, spacing: MemoraSpacing.md) {
          MemoraLivingIllustration(illustration: illustration, width: 168, interactive: true)
            .layoutPriority(-1)
          Spacer(minLength: 0)
          action()
            .fixedSize()
        }
      }
    }
    .multilineTextAlignment(.leading)
    .fixedSize(horizontal: false, vertical: true)
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, minHeight: isLarge ? 0 : minHeight, alignment: .topLeading)

    if let tone {
      card.memoraTone(tone)
    } else {
      card
        .foregroundStyle(MemoraPalette.textPrimary)
        .memoraCard()
    }
  }
}

extension MemoraTonePanel where Action == EmptyView {
  init(tone: MemoraTone?, illustration: MemoraIllustration, title: LocalizedStringKey,
       message: LocalizedStringKey? = nil, minHeight: CGFloat = 300) {
    self.init(tone: tone, illustration: illustration, title: title, message: message,
              minHeight: minHeight) { EmptyView() }
  }
}

/// Gives a card the ordinary 20pt page inset, minus whatever its container
/// already applies, so cards never end up narrower than their neighbours.
private struct MemoraPageInset: ViewModifier {
  @State private var extra: CGFloat = MemoraSpacing.screen

  func body(content: Content) -> some View {
    content
      .padding(.horizontal, extra)
      .frame(maxWidth: .infinity)
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
        let window = WindowSafeArea.width
        guard window > 0, width > 0 else { return }
        let existing = max(0, window - width) / 2
        // Forms already keep their cards at 16pt; anything close is left alone.
        let next = existing >= MemoraSpacing.md ? 0 : MemoraSpacing.screen - existing
        if abs(next - extra) > 0.5 { extra = next }
      }
  }
}

extension View {
  func memoraPageInset() -> some View { modifier(MemoraPageInset()) }
}

extension DocumentPDFRenderer.Band {
  /// Printed pages always use the light values, like the other exports.
  init(tone: MemoraTone) {
    let values = tone.values(isDark: false)
    func rgb(_ hex: UInt32) -> [CGFloat] {
      [CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255]
    }
    self.init(surface: rgb(values.surface), text: rgb(values.text), quiet: rgb(values.sub))
  }
}
