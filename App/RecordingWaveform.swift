import Combine
import SwiftUI

/// A live waveform from the microphone level. Silence is the approved dotted
/// baseline; sound grows bars around the centre. The history is local to this
/// small view and freezes while the recording is paused.
struct RecordingWaveform: View {
  @Environment(MemoraModel.self) private var model
  @State private var history = Array(repeating: Double(0), count: 56)
  @State private var tick = Timer.publish(every: 0.06, on: .main, in: .common).autoconnect()

  private var isSilent: Bool { history.allSatisfy { $0 < 0.02 } }

  var body: some View {
    Canvas { context, size in
      let ink = MemoraPalette.textPrimary.opacity(isSilent ? 0.28 : 0.55)
      if isSilent {
        for x in stride(from: 1.5, to: size.width, by: 4.0) {
          let dot = CGRect(x: x, y: size.height / 2 - 1, width: 2, height: 2)
          context.fill(Path(ellipseIn: dot), with: .color(ink))
        }
        return
      }
      let step = size.width / CGFloat(history.count)
      let barWidth = max(1.5, step * 0.52)
      for (index, level) in history.enumerated() {
        let amplitude = CGFloat(pow(max(0, min(1, level)), 0.6)) * size.height
        let height = max(2, amplitude)
        let rect = CGRect(x: CGFloat(index) * step + (step - barWidth) / 2,
                          y: (size.height - height) / 2,
                          width: barWidth, height: height)
        context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(ink))
      }
    }
    .onReceive(tick) { _ in
      guard model.isRecording, !model.isRecordingPaused else { return }
      history.removeFirst()
      history.append(model.levelMeter.level)
    }
    .onChange(of: model.isRecording) { _, recording in
      if !recording { history = Array(repeating: 0, count: history.count) }
    }
    .accessibilityHidden(true)
  }
}
