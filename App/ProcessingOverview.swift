import SwiftUI

struct ProcessingOverview: View {
  @Environment(MemoraModel.self) private var model
  var meeting: Meeting

  var body: some View {
    VStack(spacing: MemoraSpacing.xxl) {
      if let drawing {
        MemoraFramePlayer(drawing: drawing, label: LocalizedStringKey(label))
          .frame(maxWidth: 320)
          .accessibilityHidden(true)
        VStack(spacing: MemoraSpacing.xs) {
          Text(label)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("ほかの画面を見ていても続きます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .multilineTextAlignment(.center)
      } else {
        MemoraPlaneProgress(value: importFraction)
          .frame(maxWidth: 320)
          .accessibilityHidden(true)
        VStack(spacing: MemoraSpacing.xs) {
          Text(label)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("ほかの画面を見ていても続きます")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
          if let startedAt = model.processing.startedAt[meeting.id] {
            ElapsedText(since: startedAt)
              .font(MemoraTypography.metadata)
              .monospacedDigit()
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityHidden(true)
          }
        }
        .multilineTextAlignment(.center)
      }
    }
    .frame(maxWidth: .infinity)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("ai.waitingStatus")
    .task(id: label) { AccessibilityNotification.Announcement(label).post() }
  }

  private var importFraction: Double {
    if case .importing(let progress) = meeting.status { return progress }
    return 0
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
    case .transcribing: "文字に起こしています"
    case .organizing: "一冊にまとめています"
    default: "準備しています"
    }
  }
}
