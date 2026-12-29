import SwiftUI

/// Every empty, filtered, missing and failed state in the app. The drawing is
/// required, so a screen cannot ship an empty state without one.
struct MemoraEmptyState: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey?
  var actionTitle: LocalizedStringKey? = nil
  var actionIcon: MemoraIcon = .plus
  var action: (() -> Void)? = nil
  /// Inside a container that already applies the 20pt page inset (the Library
  /// browser), compact accessibility text uses that inset instead of adding a
  /// second one that would squeeze long messages.
  var parentProvidesInset = false
  /// List rows already carry their own vertical rhythm; an embedded empty state
  /// can remove the full-screen breathing room that would push its title below
  /// the fold on a small phone.
  var verticalPadding: CGFloat? = nil

  init(illustration: MemoraIllustration, title: LocalizedStringKey,
       message: LocalizedStringKey? = nil, actionTitle: LocalizedStringKey? = nil,
       actionIcon: MemoraIcon = .plus, parentProvidesInset: Bool = false,
       verticalPadding: CGFloat? = nil,
       action: (() -> Void)? = nil) {
    self.illustration = illustration
    self.title = title
    self.message = message
    self.actionTitle = actionTitle
    self.actionIcon = actionIcon
    self.parentProvidesInset = parentProvidesInset
    self.verticalPadding = verticalPadding
    self.action = action
  }

  var body: some View {
    let compact = typeSize.isAccessibilitySize
    VStack(spacing: compact ? MemoraSpacing.sm : MemoraSpacing.lg) {
      if !compact {
        MemoraLivingIllustration(illustration: illustration)
      }
      VStack(spacing: compact ? MemoraSpacing.xs : MemoraSpacing.sm) {
        Group {
          if compact {
            Text(title).font(MemoraTypography.rowTitle)
          } else {
            Text(title).memoraDrawingTitle()
          }
        }
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
        .memoraTitleReveal()
        if let message {
          Text(message)
            .font(compact ? MemoraTypography.caption : MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineSpacing(compact ? 0 : MemoraSpacing.xs)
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
    .padding(.horizontal, compact && parentProvidesInset ? 0 : MemoraSpacing.screen)
    .frame(maxWidth: .infinity)
    .padding(.vertical, compact ? 0 : (verticalPadding ?? MemoraSpacing.lg))
  }
}
