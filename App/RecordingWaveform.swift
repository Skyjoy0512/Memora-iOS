import Combine
import SwiftUI

/// A live voice line from the microphone. The 56-level history survives moving
/// between the compact card, overview and details, so the line never restarts.
/// Silence rests quietly; a paused recording lies still in gray.
struct RecordingWaveform: View {
  @Environment(MemoraModel.self) private var model
  @Binding var history: [Double]
  @State private var tick = Timer.publish(every: 0.06, on: .main, in: .common).autoconnect()

  private var isPaused: Bool {
    !model.isRecording || model.isRecordingPaused || model.isSavingCapture
  }

  var body: some View {
    MemoraVoiceLine(levels: history, isPaused: isPaused)
      .onReceive(tick) { _ in
        guard model.isRecording, !model.isRecordingPaused, model.levelMeter.isActive else { return }
        var next = history
        next.removeFirst()
        next.append(model.levelMeter.level)
        history = next
      }
      .onChange(of: model.isRecording) { _, recording in
        if !recording { history = Array(repeating: 0, count: history.count) }
      }
      .accessibilityHidden(true)
  }
}
