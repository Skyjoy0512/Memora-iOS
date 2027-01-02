import Foundation

enum MeetingSource: String, Hashable, Codable {
  case recording
  case importFile
  /// A phone call placed from Memora.
  case call
  /// A recording made on the paired Apple Watch.
  case appleWatch

  var label: String {
    switch self {
    case .recording:
      "録音"
    case .importFile:
      "取り込み"
    case .call:
      "通話"
    case .appleWatch:
      "Apple Watch"
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .recording: .waveform
    case .importFile: .waveform
    case .call: .phoneFill
    case .appleWatch: .waveform
    }
  }
}

extension MeetingSource {
  /// A kind this build does not know — a record saved as a phone call while
  /// that feature existed, say — reads as an import, so one record can never
  /// make the whole library unreadable.
  init(from decoder: Decoder) throws {
    let raw = try decoder.singleValueContainer().decode(String.self)
    self = MeetingSource(rawValue: raw) ?? .importFile
  }
}
