import Foundation

/// Decides what the restore sheet should show after looking at a chosen folder.
/// Detection can fail on a locked or provider-backed package; trying the plain
/// restore path lets `passwordRequired` still open the password screen while a
/// genuinely unreadable package ends with the normal error message.
enum BackupRestoreFlow {
  enum Action: Equatable {
    case requestPassword
    case restoreWithoutPassword
    case fail
  }

  static func action(for kind: BackupPackage.PackageKind) -> Action {
    switch kind {
    case .encrypted: .requestPassword
    case .plain: .restoreWithoutPassword
    }
  }

  static func action(after error: any Error) -> Action {
    if let backup = error as? BackupPackage.BackupError {
      switch backup {
      case .passwordRequired: return .requestPassword
      case .unreadable: return .restoreWithoutPassword
      default: return .fail
      }
    }
    return .fail
  }
}
