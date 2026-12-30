import SwiftUI

/// Every empty, filtered, missing and failed state in the app. The drawing is
/// required, so a screen cannot ship an empty state without one.
struct MemoraEmptyState: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.memoraInk) private var ink
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey?
  var actionTitle: LocalizedStringKey? = nil
  var actionIcon: MemoraIcon = .plus
  var action: (() -> Void)? = nil
  /// Kept for callers. The card now measures the inset its container applies.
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
    if ink != nil {
      // Already on a coloured surface: no card inside a card.
      onSurface
    } else {
      MemoraTonePanel(tone: illustration.isOwnThing ? .suna : nil, illustration: illustration,
                      title: title, message: message) {
        if let actionTitle, let action {
          Button(action: action) {
            Label { Text(actionTitle) } icon: { Image(icon: actionIcon) }
          }
          .buttonStyle(MemoraButtonStyle(height: 44))
        }
      }
      .memoraEnter()
      .memoraPageInset()
      .listRowInsets(EdgeInsets())
      .padding(.vertical, typeSize.isAccessibilitySize ? 0 : MemoraSpacing.sm)
    }
  }

  private var onSurface: some View {
    VStack(spacing: MemoraSpacing.md) {
      if !typeSize.isAccessibilitySize {
        MemoraLivingIllustration(illustration: illustration, width: 168, interactive: true)
      }
      Text(title)
        .font(MemoraTypography.sectionHeading)
        .accessibilityAddTraits(.isHeader)
      if let message {
        Text(message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(.memoraQuiet)
      }
      if let actionTitle, let action {
        Button(action: action) {
          Label { Text(actionTitle) } icon: { Image(icon: actionIcon) }
        }
        .buttonStyle(MemoraButtonStyle())
      }
    }
    .multilineTextAlignment(.center)
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity)
  }
}

extension MemoraIllustration {
  /// Sand is for the person's own things that are not there yet. What is
  /// missing, failed or belongs to a service stays on a white card.
  var isOwnThing: Bool {
    switch self {
    case .minutes, .folder, .tasks, .star, .notebook, .draft, .shelf, .chat, .flag,
         .stamp, .signpost, .glossary, .place, .calendar, .easel, .mic, .voice, .ink,
         .jar, .gift, .omi, .nearby, .device, .lock, .download, .mac, .link, .letter:
      true
    case .search, .people, .sources, .trash, .offline, .error, .tools, .done, .gone,
         .telescope, .tape, .camera, .phone:
      false
    }
  }
}
