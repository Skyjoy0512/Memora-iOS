import Foundation

@main
enum SpeechInputChecks {
  static func main() throws {
    precondition(SpeechInputPolicy.requiresOnDeviceRecognition)
    precondition(SpeechInputPolicy.unavailableMessage == "このiPhoneでは端末内の音声入力を利用できません。文字で入力してください。")
    precondition(SpeechInputPolicy.startDecision(recognizerAvailable: true, supportsOnDeviceRecognition: false)
      == .reject(SpeechInputPolicy.unavailableMessage),
      "unsupported on-device recognition must stop before starting voice input")
    precondition(SpeechInputPolicy.startDecision(recognizerAvailable: false, supportsOnDeviceRecognition: true)
      == .reject(SpeechInputPolicy.unavailableMessage))
    precondition(SpeechInputPolicy.availabilityDecision(recognizerAvailable: true,
      supportsOnDeviceRecognition: true, isAvailable: false)
      == .reject(SpeechInputPolicy.temporarilyUnavailableMessage))
    precondition(SpeechInputPolicy.availabilityDecision(recognizerAvailable: true,
      supportsOnDeviceRecognition: true, isAvailable: true) == .proceed)
    precondition(!SpeechInputPolicy.temporarilyUnavailableMessage.contains("インターネット接続"))

    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let service = try String(contentsOf: root.appendingPathComponent("App/SpeechInputService.swift"), encoding: .utf8)
    precondition(service.contains("request.requiresOnDeviceRecognition = SpeechInputPolicy.requiresOnDeviceRecognition"),
                 "speech requests must always require on-device recognition")
    precondition(!service.contains("requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition"))
    precondition(!service.contains("インターネット接続を確認してください"),
                 "on-device voice input must not ask about internet connectivity")
    let decision = service.range(of: "SpeechInputPolicy.availabilityDecision")!.lowerBound
    let permission = service.range(of: "requestSpeechPermission()")!.lowerBound
    let request = service.range(of: "SFSpeechAudioBufferRecognitionRequest()")!.lowerBound
    precondition(decision < permission && decision < request,
                 "the on-device support check must run before permissions and request creation")
    for path in ["App/AIComposerBar.swift", "App/JournalWriteSheet.swift"] {
      let source = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
      precondition(source.contains("SpeechInputService"), "\(path) must use the shared speech input service")
      precondition(source.contains("speechInput.errorMessage"), "\(path) must show the on-device guidance")
    }
    print("SpeechInputChecks: passed (on-device-only decision, unsupported device creates no request, guidance copy, Ask AI and Journal wiring)")
  }
}
