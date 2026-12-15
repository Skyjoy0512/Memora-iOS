#if DEBUG
import Foundation

/// The phase the Lab preview is presenting. Thinking終了 and キャンセル both
/// release into the exiting envelope; the chat copy differs, never the colour
/// or an error tint.
enum IntelligenceMotionLabStage: String, CaseIterable, Sendable {
  case thinking
  case streaming
  case finished
  case cancelled

  var isProcessing: Bool {
    self == .thinking || self == .streaming
  }

  var activity: IntelligenceMotionActivity {
    switch self {
    case .thinking: .thinking
    case .streaming: .streaming
    case .finished, .cancelled: .idle
    }
  }

  var title: String {
    switch self {
    case .thinking: "Thinking"
    case .streaming: "Streaming"
    case .finished: "終了（待機）"
    case .cancelled: "キャンセル（待機）"
    }
  }
}
#endif
