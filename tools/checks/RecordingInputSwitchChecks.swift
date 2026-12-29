import Foundation

enum InputSwitchEventFixture: Equatable {
  case inputSwitched
  case inputLost(String)
}

enum InputSwitchDiagnosticCounterFixture {
  case recordingPause
}

final class InputSwitchDiagnosticFixture {
  private(set) var pauseCount = 0
  func count(_ event: InputSwitchDiagnosticCounterFixture) {
    if event == .recordingPause { pauseCount += 1 }
  }
}

final class InputSwitchRecorderFixture {
  var isRecording = false
  private(set) var pauses = 0
  func pause() {
    isRecording = false
    pauses += 1
  }
}

final class RecordingInputSwitchMicrophoneFixture {
  var hasInstalledTap = true
  private(set) var stops = 0
  func stop() {
    if hasInstalledTap { stops += 1 }
    hasInstalledTap = false
  }
  func start() {
    hasInstalledTap = true
  }
}

@main
@MainActor
enum RecordingInputSwitchChecks {
  static func main() async {
    // Two route changes during one switch attempt rebuild the microphone once
    // and tell the person once; capture stays in the recording phase.
    let twice = RecordingInputSwitchFixture()
    twice.switchInput(reason: "first route")
    twice.switchInput(reason: "second route")
    try? await Task.sleep(for: .milliseconds(1_200))
    precondition(twice.resumeCalls == 1, "two rapid route changes must resume once")
    precondition(twice.microphone?.hasInstalledTap == true)
    precondition(!twice.isPauseRequested)
    precondition(twice.inputSwitch == nil)
    precondition(twice.events == [.inputSwitched], "two rapid route changes must announce once")
    precondition(twice.run.phase == .recording)

    // A person's pause during the retry window wins: the cancelled reconnect
    // must not resume or announce anything.
    let paused = RecordingInputSwitchFixture()
    paused.switchInput(reason: "route while paused")
    try? await Task.sleep(for: .milliseconds(80))
    paused.pause()
    try? await Task.sleep(for: .milliseconds(1_500))
    precondition(paused.resumeCalls == 0, "manual pause must cancel the pending switch")
    precondition(paused.isPauseRequested)
    precondition(paused.microphone?.hasInstalledTap == false)
    precondition(paused.inputSwitch == nil)
    precondition(paused.events.isEmpty)

    // A reconnect that fails both attempts falls back to the existing pause
    // and one explanation, never to dropping the recording.
    let failed = RecordingInputSwitchFixture()
    failed.resumeSucceeds = false
    failed.switchInput(reason: "bluetooth route")
    try? await Task.sleep(for: .milliseconds(1_800))
    precondition(failed.resumeCalls == 2, "the reconnect gets exactly two attempts")
    precondition(failed.isPauseRequested)
    precondition(failed.microphone?.hasInstalledTap == false)
    precondition(failed.inputSwitch == nil)
    precondition(failed.events == [.inputLost("bluetooth route")])

    // If the person had already paused before the route change, a switch must
    // not start capture again.
    let manual = RecordingInputSwitchFixture()
    manual.pause()
    manual.switchInput(reason: "route after manual pause")
    try? await Task.sleep(for: .milliseconds(600))
    precondition(manual.resumeCalls == 0)
    precondition(manual.isPauseRequested)
    precondition(manual.microphone?.hasInstalledTap == false)
    precondition(!manual.events.contains(.inputSwitched))

    print("RecordingInputSwitchChecks: passed (two rapid switches coalesce to one resume and one notice, manual pause cancels a pending switch, two failed reconnects pause with one inputLost notice, existing pause never auto-resumes; microphone/session are fixtures, real route notifications need a device)")
  }
}

@MainActor
final class RecordingInputSwitchFixture {
  var run = RecordingRunCoordinator()
  var isContinuous = true
  var isPauseRequested = false
  var inputSwitch: Task<Void, Never>?
  var microphone: RecordingInputSwitchMicrophoneFixture? = .init()
  var recorder: InputSwitchRecorderFixture? = .init()
  var recordedDuration: TimeInterval?
  var diagnostic: InputSwitchDiagnosticFixture? = .init()
  var onInterruption: ((InputSwitchEventFixture) -> Void)?
  var events: [InputSwitchEventFixture] = []
  var resumeCalls = 0
  var resumeSucceeds = true

  init() {
    if let id = run.begin() { _ = run.markRecording(id) }
    onInterruption = { [weak self] event in self?.events.append(event) }
  }

  func resume() -> Bool {
    resumeCalls += 1
    guard resumeSucceeds else { return false }
    guard run.phase == .recording, !isPauseRequested else { return false }
    microphone?.start()
    isPauseRequested = false
    return true
  }
}
