import SwiftUI

/// Every empty, filtered, missing and failed state in the app. The drawing is
/// required, so a screen cannot ship an empty state without one.
struct MemoraEmptyState: View {
  private enum Drawing {
    case illustration(MemoraIllustration)
    case legacyIcon(MemoraIcon)
  }

  private var drawing: Drawing
  var title: LocalizedStringKey
  var message: LocalizedStringKey
  var actionTitle: LocalizedStringKey? = nil
  var actionIcon: MemoraIcon = .plus
  var action: (() -> Void)? = nil

  init(illustration: MemoraIllustration, title: LocalizedStringKey, message: LocalizedStringKey,
       actionTitle: LocalizedStringKey? = nil, actionIcon: MemoraIcon = .plus,
       action: (() -> Void)? = nil) {
    drawing = .illustration(illustration)
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.actionIcon = actionIcon
    self.action = action
  }

  /// Existing callers keep their current icon until the empty-state pass moves
  /// them to one of the thirteen illustrations.
  init(icon: MemoraIcon, title: LocalizedStringKey, message: LocalizedStringKey,
       actionTitle: LocalizedStringKey? = nil, actionIcon: MemoraIcon = .plus,
       action: (() -> Void)? = nil) {
    drawing = .legacyIcon(icon)
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.actionIcon = actionIcon
    self.action = action
  }

  var body: some View {
    VStack(spacing: MemoraSpacing.lg) {
      switch drawing {
      case .illustration(let illustration):
        illustration.image
      case .legacyIcon(let icon):
        Image(icon: icon, size: MemoraIconMetrics.emptyState)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(height: MemoraSpacing.touchTarget)
          .accessibilityHidden(true)
      }
      VStack(spacing: MemoraSpacing.sm) {
        Text(title)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityAddTraits(.isHeader)
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineSpacing(MemoraSpacing.xs)
      }
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      if let actionTitle, let action {
        Button(action: action) {
          Label { Text(actionTitle) } icon: { Image(icon: actionIcon) }
        }
        .buttonStyle(MemoraButtonStyle())
      }
    }
    .frame(maxWidth: MemoraSpacing.messageWidth)
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
    .padding(.vertical, MemoraSpacing.lg)
  }
}
