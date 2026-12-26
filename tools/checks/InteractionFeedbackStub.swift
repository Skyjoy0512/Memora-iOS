/// Host-check stand-in for the UIKit-backed InteractionFeedback singleton.
struct InteractionFeedback {
  enum Kind {
    case tap
    case selection
    case success
    case error
    case recordingWarning
  }

  static let shared = InteractionFeedback()

  func send(_ kind: Kind) {}
  func sendRecordingWarning() {}
}
