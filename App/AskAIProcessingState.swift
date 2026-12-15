import Foundation

/// The real Ask AI phases that the motion follows. It is derived from the
/// message being formed, never from a timer or a decorative "AI" flag.
enum AskAIProcessingState: Equatable, Sendable {
  case idle
  case thinking
  case toolExecution
  case streaming
  case waitingForInput
}
