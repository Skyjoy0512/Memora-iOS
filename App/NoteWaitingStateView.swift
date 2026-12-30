import SwiftUI

/// The four note waiting moments: ready to transcribe, ready to summarise,
/// queued for a summary, or stopped. One looping drawing, a centred title and
/// message, and at most two actions that share a row only when both fit.
struct NoteWaitingStateView: View {
  var drawing: String
  var title: String
  var message: String
  var primaryTitle: String?
  var primaryAction: (() -> Void)?
  var secondaryTitle: String?
  var secondaryAction: (() -> Void)?

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(spacing: MemoraSpacing.lg) {
      MemoraLoopingDrawing(name: drawing)
        .frame(maxWidth: 232)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)

      VStack(spacing: MemoraSpacing.xs) {
        Text(title)
          .memoraCalmTitle(28)
          .fixedSize(horizontal: false, vertical: true)
        if !message.isEmpty {
          Text(message)
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("ai.waitingStatus")
      .task(id: title) { AccessibilityNotification.Announcement(title).post() }

      actions
        .padding(.top, MemoraSpacing.sm)
    }
    .frame(maxWidth: .infinity)
  }

  @ViewBuilder private var actions: some View {
    if let primaryTitle, let primaryAction {
      if let secondaryTitle, let secondaryAction {
        let primary = Button(primaryTitle, action: primaryAction)
          .buttonStyle(MemoraButtonStyle(height: 52))
        let secondary = Button(secondaryTitle, action: secondaryAction)
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
        if typeSize.isAccessibilitySize {
          VStack(spacing: MemoraSpacing.md) {
            primary
            secondary
          }
        } else {
          ViewThatFits(in: .horizontal) {
            HStack(spacing: MemoraSpacing.md) {
              primary
              secondary
            }
            VStack(spacing: MemoraSpacing.md) {
              primary
              secondary
            }
          }
        }
      } else {
        Button(primaryTitle, action: primaryAction)
          .buttonStyle(MemoraButtonStyle(height: 52))
      }
    } else if let secondaryTitle, let secondaryAction {
      Button(secondaryTitle, action: secondaryAction)
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
    }
  }
}
