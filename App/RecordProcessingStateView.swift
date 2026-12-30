import SwiftUI

/// Waiting and recovery use the same reading hierarchy without a separate card.
/// When a moving drawing is given, the state fills the screen above one bottom
/// action, as the transcription and summary waiting screens do.
struct RecordProcessingStateView: View {
  var title: String
  var message = ""
  var actionTitle: String
  var action: () -> Void
  var drawing: MemoraFramePlayer.Drawing? = nil
  var usesWhiteButton = false
  @State private var availableWidth: CGFloat = 0

  var body: some View {
    if let drawing {
      VStack(spacing: MemoraSpacing.page) {
        MemoraFramePlayer(drawing: drawing, label: LocalizedStringKey(title))
          // On a 375 pt phone a full-width drawing pushes the message under
          // the composer blur; keep the drawing above the text there.
          .frame(maxWidth: availableWidth > 0 && availableWidth < 350 ? 230 : 320)
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          if !title.isEmpty {
            Text(title)
              .memoraCalmTitle(28)
              .fixedSize(horizontal: false, vertical: true)
          }
          if !message.isEmpty {
            Text(message)
              .font(MemoraTypography.secondary)
              .foregroundStyle(.memoraQuiet)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ai.waitingStatus")
        .task(id: title) { AccessibilityNotification.Announcement(title).post() }
      }
      .frame(maxWidth: .infinity)
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width
      } action: { width in
        if abs(availableWidth - width) > 0.5 { availableWidth = width }
      }
    } else {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        if !title.isEmpty {
          Text(title)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        }
        if !message.isEmpty {
          Text(message)
            .font(MemoraTypography.secondary)
            .foregroundStyle(.memoraQuiet)
            .fixedSize(horizontal: false, vertical: true)
        }
        Button(actionTitle, action: action)
          .buttonStyle(MemoraButtonStyle())
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

}
