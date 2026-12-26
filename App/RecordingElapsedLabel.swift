import SwiftUI

/// Recording status and elapsed time. Only the timer leaves read the
/// once-a-second value, so the sheet itself never redraws on a tick.
struct RecordingElapsedLabel: View {
  enum Style {
    case overview
    case compactCard
    case details
  }

  @Environment(MemoraModel.self) private var model
  @Binding var history: [Double]
  var style: Style = .overview

  var body: some View {
    Group {
      switch style {
      case .overview:
        VStack(spacing: MemoraSpacing.xs) {
          statusRow
          RecordingTimerText(size: 68, weight: .regular)
        }
      case .compactCard:
        VStack(spacing: MemoraSpacing.xs) {
          statusRow
          RecordingTimerText(size: 52, weight: .regular)
        }
      case .details:
        HStack(spacing: MemoraSpacing.md) {
          recordingDot(size: 10)
          RecordingTimerText(size: 20, weight: .regular)
          if model.isSavingCapture {
            MemoraGatheringLine()
              .frame(width: 120, height: 30)
          } else {
            RecordingWaveform(history: $history)
              .frame(width: 120, height: 30)
              .memoraLineIn()
          }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(status)、録音時間 \(MemoraFormat.duration(model.recordingElapsed))")
      }
    }
    .frame(maxWidth: .infinity)
  }

  private var statusRow: some View {
    HStack(spacing: MemoraSpacing.sm) {
      recordingDot(size: 11)
      Text(status)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
  }

  @ViewBuilder private func recordingDot(size: CGFloat) -> some View {
    if model.isRecording && !model.isRecordingPaused && !model.isSavingCapture {
      MemoraRecordingDot(size: size)
    }
  }

  private var status: String {
    if model.isSavingCapture { return "保存しています…" }
    return model.isRecordingPaused ? "一時停止中" : "録音中"
  }
}

/// The large time in the compact card and overview. Its size follows the
/// approved recording mock instead of a heading token.
struct RecordingTimerText: View {
  @Environment(MemoraModel.self) private var model
  var size: CGFloat = 52
  var weight: Font.Weight = .regular

  var body: some View {
    Text(MemoraFormat.duration(model.recordingElapsed))
      .memoraRecordingTime(size, weight: weight)
      .monospacedDigit()
      .foregroundStyle(MemoraPalette.textPrimary)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .accessibilityLabel("録音時間 \(MemoraFormat.duration(model.recordingElapsed))")
  }
}
