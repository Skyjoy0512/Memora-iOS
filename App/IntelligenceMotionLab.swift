#if DEBUG
import SwiftUI

/// DEBUG-only B — Flow Motion Lab. It previews the actual Ask AI conversation
/// components over the production background layer and drives the same
/// controller/state interface that the opt-in Ask AI hook uses.
struct IntelligenceMotionLab: View {
  @Environment(\.dismiss) private var dismiss
  @State private var controller = IntelligenceMotionController()
  @State private var stage = IntelligenceMotionLabStage.thinking
  @State private var appearance = IntelligenceMotionConfiguration.Appearance.light
  @State private var displayedText = ""
  @State private var streamingTask: Task<Void, Never>?
  @State private var scenarioTask: Task<Void, Never>?
  @State private var showsInspector = false
  @State private var didStart = false
  @State private var draft = ""
  @State private var attachment: AIAttachment?

  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      IntelligenceMotionLabConversation(
        controller: controller,
        stage: stage,
        displayedText: displayedText,
        draft: $draft,
        attachment: $attachment,
        onStop: cancelStreaming
      )
      if !isCleanPreview {
        controlsOverlay
      }
    }
    .preferredColorScheme(appearance == .dark ? .dark : .light)
    .sheet(isPresented: $showsInspector) {
      IntelligenceMotionLabInspector(
        controller: controller,
        appearance: $appearance,
        stage: $stage,
        onPlay: play,
        onPause: pause,
        onRestart: restart,
        onThinking: startThinking,
        onStreaming: startStreaming,
        onFinish: finishThinking,
        onCancel: cancelStreaming
      )
      .preferredColorScheme(appearance == .dark ? .dark : .light)
    }
    .onAppear { startIfNeeded() }
    .onDisappear {
      streamingTask?.cancel()
      streamingTask = nil
      scenarioTask?.cancel()
      scenarioTask = nil
    }
  }

  private var isCleanPreview: Bool {
    ProcessInfo.processInfo.environment["MEMORA_MOTION_LAB_CLEAN"] == "1"
  }

  private var controlsOverlay: some View {
    HStack(spacing: MemoraSpacing.sm) {
      Button {
        dismiss()
      } label: {
        Image(icon: .xmark, size: 17)
          .frame(width: 44, height: 44)
          .contentShape(Circle())
          .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Motion Labを閉じる")

      Button {
        showsInspector = true
      } label: {
        Image(icon: .sliderHorizontal3, size: 17)
          .frame(width: 44, height: 44)
          .contentShape(Circle())
          .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Motion Labの調整を開く")
    }
    .padding(.trailing, MemoraSpacing.screen)
    .padding(.bottom, 76)
  }

  private func startIfNeeded() {
    guard !didStart else { return }
    didStart = true
    if let raw = ProcessInfo.processInfo.environment["MEMORA_MOTION_LAB_SCHEME"],
       let requested = IntelligenceMotionConfiguration.Appearance(rawValue: raw) {
      appearance = requested
    }
    if let raw = ProcessInfo.processInfo.environment["MEMORA_MOTION_LAB_FPS"],
       let fps = Int(raw), let requested = IntelligenceMotionConfiguration.FrameRate(rawValue: fps) {
      controller.updateConfiguration { $0.frameRate = requested }
    }
    if requestedScenario == "lifecycle" {
      // Start on the monochrome finished screen, then let the scenario begin
      // a fresh Thinking turn so the video shows the natural idle entrance.
      streamingTask?.cancel()
      streamingTask = nil
      displayedText = IntelligenceMotionLabConversation.answer
      stage = .finished
      controller.apply(.idle)
    } else {
      startThinking()
    }
    startScenarioIfRequested()
  }

  private var requestedScenario: String? {
    ProcessInfo.processInfo.environment["MEMORA_MOTION_LAB_SCENARIO"]
  }

  private func startScenarioIfRequested() {
    guard let scenario = requestedScenario else { return }
    scenarioTask?.cancel()
    scenarioTask = Task { @MainActor in
      if scenario == "lifecycle" {
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        startThinking()
        try? await Task.sleep(for: .seconds(2.4))
        guard !Task.isCancelled else { return }
        startStreaming()
        try? await Task.sleep(for: .seconds(2.8))
        guard !Task.isCancelled else { return }
        finishThinking()
        return
      }
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled else { return }
      switch scenario {
      case "inspector":
        showsInspector = true
      case "thinking":
        break
      case "streaming":
        startStreaming()
      case "finished":
        finishThinking()
      case "cancelled":
        cancelStreaming()
      default:
        break
      }
    }
  }

  private func startThinking() {
    streamingTask?.cancel()
    streamingTask = nil
    displayedText = ""
    stage = .thinking
    controller.apply(.thinking)
  }

  private func startStreaming() {
    if stage != .streaming {
      streamingTask?.cancel()
      streamingTask = nil
      displayedText = ""
    }
    stage = .streaming
    controller.apply(.streaming)
    if streamingTask == nil {
      startStreamingText()
    }
  }

  private func startStreamingText() {
    let characters = Array(IntelligenceMotionLabConversation.answer)
    displayedText = ""
    streamingTask = Task { @MainActor in
      for end in stride(from: 20, through: characters.count + 19, by: 20) {
        guard !Task.isCancelled else { return }
        displayedText = String(characters.prefix(min(end, characters.count)))
        try? await Task.sleep(for: .milliseconds(55))
      }
      guard !Task.isCancelled else { return }
      streamingTask = nil
    }
  }

  private func finishThinking() {
    streamingTask?.cancel()
    streamingTask = nil
    displayedText = IntelligenceMotionLabConversation.answer
    stage = .finished
    controller.apply(.idle)
  }

  private func cancelStreaming() {
    streamingTask?.cancel()
    streamingTask = nil
    displayedText = ""
    stage = .cancelled
    controller.apply(.idle)
  }

  private func play() {
    if controller.isPreviewPaused {
      controller.resume()
    } else if !stage.isProcessing || !controller.isEffectRunning {
      startThinking()
    }
  }

  private func pause() {
    controller.pause()
  }

  private func restart() {
    streamingTask?.cancel()
    streamingTask = nil
    scenarioTask?.cancel()
    scenarioTask = nil
    displayedText = ""
    stage = .thinking
    controller.restart()
  }
}
#endif
