import Foundation

/// Voice input always requires on-device recognition. This decision is kept
/// separate so it can be checked without touching the microphone or speech
/// frameworks.
enum SpeechInputPolicy {
  static let requiresOnDeviceRecognition = true
  static let unavailableMessage = "このiPhoneでは端末内の音声入力を利用できません。文字で入力してください。"
  static let temporarilyUnavailableMessage = "端末内の音声入力を今は利用できません。文字で入力してください。"

  enum StartDecision: Equatable {
    case proceed
    case reject(String)
  }

  static func startDecision(recognizerAvailable: Bool,
                            supportsOnDeviceRecognition: Bool) -> StartDecision {
    guard recognizerAvailable else { return .reject(unavailableMessage) }
    guard supportsOnDeviceRecognition else { return .reject(unavailableMessage) }
    return .proceed
  }

  static func availabilityDecision(recognizerAvailable: Bool,
                                   supportsOnDeviceRecognition: Bool,
                                   isAvailable: Bool) -> StartDecision {
    let initial = startDecision(recognizerAvailable: recognizerAvailable,
                                supportsOnDeviceRecognition: supportsOnDeviceRecognition)
    guard case .proceed = initial else { return initial }
    guard isAvailable else { return .reject(temporarilyUnavailableMessage) }
    return .proceed
  }
}
