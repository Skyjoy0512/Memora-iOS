import SwiftUI

struct MeetingStatusLabel: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var status: MeetingStatus

  var body: some View {
    Group {
      if isProcessing {
        HStack(spacing: MemoraSpacing.xs) {
          MemoraSpinner(size: 16, color: color)
          Text(status.shortLabel)
        }
      } else {
        Text(status.shortLabel)
      }
    }
    .contentTransition(.opacity)
    .font(MemoraTypography.metadata.weight(.medium))
    .foregroundStyle(color)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: status)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(status.shortLabel)
  }

  private var isProcessing: Bool {
    switch status {
    case .importing, .transcribing, .organizing: true
    default: false
    }
  }

  private var color: Color {
    switch status {
    case .partialFailure: MemoraPalette.warning
    case .failed: MemoraPalette.danger
    default: MemoraPalette.textSecondary
    }
  }
}
