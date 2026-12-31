import AVFAudio
import SwiftUI

/// The microphone in use right now, read from iOS rather than from the setting.
struct RecordingMicrophonePill: View {
  @Environment(MemoraModel.self) private var model
  @State private var current = AVAudioSession.sharedInstance().currentMicrophone
  @State private var isPresented = false

  var body: some View {
    Button { isPresented = true } label: {
      HStack(spacing: MemoraSpacing.xs) {
        Image(icon: (current?.choice ?? .iPhone).icon, size: 16)
          .accessibilityHidden(true)
        Text(current?.name ?? "マイクを確認中")
          .font(MemoraTypography.fact)
          .lineLimit(1)
        Image(icon: .chevronDown, size: 14)
          .accessibilityHidden(true)
      }
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.section)
      .background(.memoraChip, in: Capsule())
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(model.isSavingCapture || !model.isRecording)
    .accessibilityLabel("マイク")
    .accessibilityValue(current?.name ?? "確認中")
    .accessibilityIdentifier("recording.microphone")
    .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
      .receive(on: DispatchQueue.main)) { _ in
      current = AVAudioSession.sharedInstance().currentMicrophone
    }
    .sheet(isPresented: $isPresented) { RecordingMicrophoneSheet() }
  }
}
