import SwiftUI

struct ProcessingOverview: View {
  @Environment(MemoraModel.self) private var model
  var meeting: Meeting

  var body: some View {
    VStack(spacing: MemoraSpacing.lg) {
      if let drawing {
        MemoraFramePlayer(drawing: drawing, label: LocalizedStringKey(label))
          .frame(maxWidth: 320)
          .accessibilityHidden(true)
        VStack(spacing: MemoraSpacing.xs) {
          Text(label)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          if let startedAt = model.processing.startedAt[meeting.id] {
            ElapsedText(since: startedAt)
              .font(MemoraTypography.secondary)
              .monospacedDigit()
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
          }
        }
        .multilineTextAlignment(.center)
      } else {
        HStack(spacing: MemoraSpacing.sm) {
          MemoraSpinner(color: MemoraPalette.textSecondary)
            .accessibilityHidden(true)
          Text(label)
          if let startedAt = model.processing.startedAt[meeting.id] {
            ElapsedText(since: startedAt)
              .monospacedDigit()
              .accessibilityHidden(true)
          }
        }
        .font(MemoraTypography.metadata.weight(.medium))
        .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("ai.waitingStatus")
    .task(id: label) { AccessibilityNotification.Announcement(label).post() }
  }

  private var drawing: MemoraFramePlayer.Drawing? {
    switch meeting.status {
    case .transcribing: .transcribing
    case .organizing: .summarizing
    default: nil
    }
  }

  private var label: String {
    switch meeting.status {
    case .importing: "音声を取り込んでいます"
    case .transcribing: "文字起こししています"
    case .organizing: "要約しています"
    default: "準備しています"
    }
  }
}
