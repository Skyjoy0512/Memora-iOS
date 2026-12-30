import Foundation

enum MeetingStatus: Hashable, Codable {
  case waitingForTranscription
  case waitingForSummary
  case importing(Double)
  case transcribing(Double)
  case organizing(String)
  case ready
  case partialFailure(String)
  case failed(String)

  var shortLabel: String {
    switch self {
    case .waitingForTranscription:
      "文字起こし前"
    case .waitingForSummary:
      "要約前"
    case .importing:
      "取り込み中"
    case .transcribing:
      "文字起こし中"
    case .organizing:
      "要約中"
    case .ready:
      "要約済み"
    case .partialFailure:
      "要約が止まりました"
    case .failed:
      "要約が止まりました"
    }
  }

  var symbol: MemoraIcon {
    switch self {
    case .waitingForTranscription:
      .waveformBadgePlus
    case .waitingForSummary:
      .sparkles
    case .importing:
      .arrowDownDoc
    case .transcribing:
      .textBubble
    case .organizing:
      .sparkles
    case .ready:
      .checkmark
    case .partialFailure:
      .exclamationmarkTriangle
    case .failed:
      .arrowClockwise
    }
  }
}
