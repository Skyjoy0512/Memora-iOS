import AVFAudio
import Foundation

/// Which microphone a recording uses. Without a choice iOS takes the headset's
/// microphone as soon as AirPods are connected, which hears the wearer and
/// little of the room. Memora therefore starts with the iPhone's own.
enum RecordingMicrophoneChoice: String, CaseIterable, Sendable {
  case iPhone, bluetooth, wired

  static let storageKey = "memora.recording.microphone"

  static func stored(_ defaults: UserDefaults = .standard) -> Self {
    defaults.string(forKey: storageKey).flatMap(Self.init(rawValue:)) ?? .iPhone
  }

  /// Bluetooth microphones are only allowed when chosen. Asking for the
  /// built-in one is not enough: with a headset playing, iOS can still
  /// deliver its microphone.
  static func options(for choice: Self) -> AVAudioSession.CategoryOptions {
    choice == .bluetooth ? [.defaultToSpeaker, .allowBluetoothHFP] : [.defaultToSpeaker]
  }

  var label: String {
    switch self {
    case .iPhone: "iPhone"
    case .bluetooth: "イヤホン"
    case .wired: "つないだマイク"
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .iPhone: .iphone
    case .bluetooth: .ear
    case .wired: .mic
    }
  }

  init?(port: AVAudioSession.Port) {
    switch port {
    case .builtInMic: self = .iPhone
    case .bluetoothHFP, .bluetoothLE: self = .bluetooth
    case .headsetMic, .usbAudio, .lineIn: self = .wired
    default: return nil
    }
  }
}

/// One microphone the person can pick now.
struct RecordingMicrophoneOption: Identifiable, Equatable, Sendable {
  var choice: RecordingMicrophoneChoice
  var name: String
  var isConnected: Bool
  var id: RecordingMicrophoneChoice { choice }

  var detail: String {
    switch choice {
    case .iPhone: "部屋の声をひろく録ります"
    case .bluetooth: isConnected ? "自分の声が中心になります" : "イヤホンをつなぐと使えます"
    case .wired: isConnected ? "マイクを向けた声が中心になります" : "つなぐと使えます"
    }
  }
}

extension AVAudioSession {
  /// Puts the session on the chosen microphone. A microphone that is no longer
  /// connected never stops a recording: the iPhone's own is used instead.
  func configureForRecording(_ choice: RecordingMicrophoneChoice = .stored()) throws {
    try setCategory(.playAndRecord, mode: .default, options: RecordingMicrophoneChoice.options(for: choice))
    try setActive(true)
    let inputs = availableInputs ?? []
    let wanted = inputs.first { RecordingMicrophoneChoice(port: $0.portType) == choice }
      ?? inputs.first { $0.portType == .builtInMic }
    try? setPreferredInput(wanted)
  }

  var currentMicrophone: RecordingMicrophoneOption? {
    guard let port = currentRoute.inputs.first, let choice = RecordingMicrophoneChoice(port: port.portType) else { return nil }
    return .init(choice: choice, name: choice == .iPhone ? "iPhoneのマイク" : port.portName, isConnected: true)
  }
}
