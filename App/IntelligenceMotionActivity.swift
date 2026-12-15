import Foundation

/// What the conversation currently needs from the motion. The resolver in
/// `MemoraModel+IntelligenceMotion` collapses reasoning and tool execution into
/// `.thinking`, and pure streaming or waiting into `.streaming`.
enum IntelligenceMotionActivity: String, Equatable, Sendable {
  case idle
  case thinking
  case streaming
}
