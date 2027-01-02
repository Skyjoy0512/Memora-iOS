import Foundation

enum WatchCompanionAvailability: Equatable {
  case checking
  case unavailable
  case notPaired
  case notInstalled
  case ready
}

enum WatchPendingImportReason: Equatable {
  case none
  case recordingInProgress
  case waitingForParts
  case unreadable
  case waiting
}
