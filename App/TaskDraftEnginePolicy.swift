import Foundation

/// Chooses between the cloud, the model on this iPhone and no draft at all.
/// Cloud is never used unless the meeting itself allows it; when it does not,
/// an available on-device model may still write the draft.
enum TaskDraftEnginePolicy {
  enum Choice: Equatable {
    case cloud
    case onDevice
    case unavailable
  }

  static func choose(configurationUsesCloud: Bool, cloudAllowed: Bool,
                     onDeviceAvailable: Bool) -> Choice {
    if configurationUsesCloud, cloudAllowed { return .cloud }
    return onDeviceAvailable ? .onDevice : .unavailable
  }
}
