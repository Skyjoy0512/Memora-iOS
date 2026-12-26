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

  var body: some View {
    if let drawing {
      VStack(spacing: MemoraSpacing.xxl) {
        MemoraFramePlayer(drawing: drawing, label: LocalizedStringKey(title))
          .frame(maxWidth: 320)
          .accessibilityHidden(true)

        VStack(spacing: MemoraSpacing.xs) {
          if !title.isEmpty {
            Text(title)
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
          if !message.isEmpty {
            Text(message)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ai.waitingStatus")
        .task(id: title) { AccessibilityNotification.Announcement(title).post() }
      }
      .frame(maxWidth: .infinity)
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
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Button(actionTitle, action: action)
          .buttonStyle(MemoraButtonStyle())
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

}
