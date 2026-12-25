import SwiftUI

struct MeetingStatusLabel: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var status: MeetingStatus

  var body: some View {
    Group {
      if isProcessing {
        HStack(spacing: MemoraSpacing.xs) {
          MemoraSpinner(size: 16)
          Text(status.shortLabel)
        }
      } else {
        Text(status.shortLabel)
      }
    }
    .contentTransition(.opacity)
    .font(MemoraTypography.metadata.weight(.medium))
    .foregroundStyle(style)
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

  private var style: AnyShapeStyle {
    switch status {
    case .ready:
      AnyShapeStyle(MemoraPalette.textSecondary)
    case .partialFailure:
      AnyShapeStyle(MemoraPalette.warning)
    case .failed:
      AnyShapeStyle(MemoraPalette.danger)
    default:
      AnyShapeStyle(MemoraPalette.textSecondary)
    }
  }
}
