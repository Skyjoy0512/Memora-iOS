import SwiftUI

/// Recording status and elapsed time. Only the timer leaves read the
/// once-a-second value, so the sheet itself never redraws on a tick.
struct RecordingElapsedLabel: View {
  enum Style {
    case overview
    case compactCard
    case details
    /// One line: the red dot and the time.
    case line
  }

  @Environment(MemoraModel.self) private var model
  @Binding var history: [Double]
  var style: Style = .overview

  var body: some View {
    Group {
      switch style {
      case .overview:
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          statusRow
          RecordingTimerText(size: 76, weight: .light)
        }
      case .compactCard:
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          statusRow
          RecordingTimerText(size: 58, weight: .light)
        }
      case .line:
        HStack(spacing: MemoraSpacing.sm) {
          recordingDot(size: 10)
          RecordingTimerText(size: 24, weight: .regular)
          if model.isRecordingPaused || model.isSavingCapture {
            Text(status)
              .font(MemoraTypography.secondary)
              .foregroundStyle(.memoraQuiet)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(status)、録音時間 \(MemoraFormat.duration(model.recordingElapsed))")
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
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var statusRow: some View {
    HStack(spacing: MemoraSpacing.sm) {
      recordingDot(size: 11)
      Text(status)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
    }
  }

  @ViewBuilder private func recordingDot(size: CGFloat) -> some View {
    if model.isRecording && !model.isRecordingPaused && !model.isSavingCapture {
      MemoraRecordingDot(size: size)
    }
  }

  private var status: String {
    if model.isSavingCapture { return "保存しています…" }
    let state = model.isRecordingPaused ? "一時停止中" : "録音中"
    guard let folder = model.recordingSpaceID.flatMap({ model.space(id: $0)?.name }) else { return state }
    return "\(state) · \(folder)"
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
