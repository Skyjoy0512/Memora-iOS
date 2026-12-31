import AVFAudio
import SwiftUI

/// Picks the microphone, during a recording or before it.
struct RecordingMicrophoneSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @AppStorage(RecordingMicrophoneChoice.storageKey) private var choice = RecordingMicrophoneChoice.iPhone
  @State private var current = AVAudioSession.sharedInstance().currentMicrophone
  @State private var isSwitching = false
  @State private var notice: String?
  @State private var history = Array(repeating: 0.0, count: 56)

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
          Text("会議は、iPhoneのマイクがおすすめです。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
          VStack(spacing: 0) {
            ForEach(options) { option in
              row(option)
              if option.id != options.last?.id { MemoraRowDivider() }
            }
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .memoraCard()
          if let notice {
            Text(notice)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("recording.microphone.notice")
          }
          if model.isRecording, !model.isRecordingPaused { level }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .background(MemoraPalette.background)
      .navigationTitle("録音に使うマイク")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
      .receive(on: DispatchQueue.main)) { _ in
      current = AVAudioSession.sharedInstance().currentMicrophone
    }
  }

  /// iOS lists a Bluetooth microphone only once it is allowed, so its row can
  /// always be tried; a wired one is known without asking.
  private var options: [RecordingMicrophoneOption] {
    let inputs = AVAudioSession.sharedInstance().availableInputs ?? []
    func port(_ choice: RecordingMicrophoneChoice) -> String? {
      inputs.first { RecordingMicrophoneChoice(port: $0.portType) == choice }?.portName
    }
    return [
      .init(choice: .iPhone, name: "iPhoneのマイク", isConnected: true),
      .init(choice: .bluetooth, name: port(.bluetooth) ?? "AirPodsなどのイヤホン", isConnected: port(.bluetooth) != nil),
      .init(choice: .wired, name: port(.wired) ?? "つないだマイク", isConnected: port(.wired) != nil)
    ]
  }

  private func row(_ option: RecordingMicrophoneOption) -> some View {
    let isEnabled = option.choice != .wired || option.isConnected
    return Button { select(option.choice) } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: option.choice.icon, size: 24)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(option.name)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(option.detail)
            .font(MemoraTypography.fact)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: MemoraSpacing.sm)
        if choice == option.choice {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled || isSwitching)
    .opacity(isEnabled ? 1 : 0.45)
    .accessibilityAddTraits(choice == option.choice ? .isSelected : [])
    .accessibilityIdentifier("recording.microphone.\(option.choice.rawValue)")
  }

  private var level: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("音の大きさ")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        RecordingWaveform(history: $history)
          .frame(maxWidth: .infinity)
          .frame(height: MemoraSpacing.page)
        Text(isSwitching ? "切り替えています" : model.isRecordingQuiet ? "声が入っていません" : "声が届いています")
          .font(MemoraTypography.fact)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, alignment: .leading)
      .memoraCard()
    }
  }

  private func select(_ wanted: RecordingMicrophoneChoice) {
    guard wanted != choice else { return }
    let previous = choice
    choice = wanted
    notice = nil
    InteractionFeedback.shared.send(.selection)
    // Before a recording nothing is running to switch; the choice is enough.
    guard model.isRecording else { return }
    isSwitching = true
    Task {
      await model.recorder.switchMicrophone()
      current = AVAudioSession.sharedInstance().currentMicrophone
      isSwitching = false
      guard current?.choice != wanted else { return }
      // Go back to what works, and say so, rather than show a wrong choice.
      choice = previous
      await model.recorder.switchMicrophone()
      current = AVAudioSession.sharedInstance().currentMicrophone
      notice = "このマイクは見つかりませんでした。つないでから、もう一度選んでください。録音は続いています。"
    }
  }
}
