import SwiftUI

/// Every empty, filtered, missing and failed state in the app. The drawing is
/// required, so a screen cannot ship an empty state without one.
struct MemoraEmptyState: View {
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey?
  var actionTitle: LocalizedStringKey? = nil
  var actionIcon: MemoraIcon = .plus
  var action: (() -> Void)? = nil

  init(illustration: MemoraIllustration, title: LocalizedStringKey,
       message: LocalizedStringKey? = nil, actionTitle: LocalizedStringKey? = nil,
       actionIcon: MemoraIcon = .plus, action: (() -> Void)? = nil) {
    self.illustration = illustration
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.actionIcon = actionIcon
    self.action = action
  }

  var body: some View {
    VStack(spacing: MemoraSpacing.lg) {
      MemoraLivingIllustration(illustration: illustration)
      VStack(spacing: MemoraSpacing.sm) {
        Text(title)
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
          .memoraTitleReveal()
        if let message {
          Text(message)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineSpacing(MemoraSpacing.xs)
            .memoraEnter()
        }
      }
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      if let actionTitle, let action {
        Button(action: action) {
          Label { Text(actionTitle) } icon: { Image(icon: actionIcon) }
        }
        .buttonStyle(MemoraButtonStyle())
        .memoraEnter()
      }
    }
    .frame(maxWidth: MemoraSpacing.messageWidth)
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
    .padding(.vertical, MemoraSpacing.lg)
  }
}
