import SwiftUI

struct MeetingStatusLabel: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var status: MeetingStatus
  @State private var showsFinished = false
  @State private var resetTask: Task<Void, Never>?

  var body: some View {
    Group {
      if isProcessing || showsFinished {
        HStack(spacing: MemoraSpacing.xs) {
          MemoraFinishingSpinner(isFinished: showsFinished && !isProcessing, size: 16)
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
    .onChange(of: status) { old, new in
      guard Self.isProcessing(old), !Self.isProcessing(new), new == .ready else { return }
      showsFinished = true
      resetTask?.cancel()
      resetTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(1_600))
        guard !Task.isCancelled else { return }
        showsFinished = false
      }
    }
    .onDisappear {
      resetTask?.cancel()
      resetTask = nil
      showsFinished = false
    }
  }

  private var isProcessing: Bool { Self.isProcessing(status) }

  private static func isProcessing(_ status: MeetingStatus) -> Bool {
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
