import Darwin
import Foundation
import Security

/// Identifies backup failures caused by the person locking the iPhone so the
/// UI can explain what happened instead of showing a generic file error.
enum BackupLockFailure {
  static let message = "画面がロックされたため止まりました。ロックを解除して、もう一度お試しください。"

  static func isLockFailure(_ error: any Error, protectedDataAvailable: Bool) -> Bool {
    if error is CancellationError { return false }
    if !protectedDataAvailable { return true }
    let nsError = error as NSError
    if nsError.domain == NSCocoaErrorDomain,
       nsError.code == NSFileReadNoPermissionError || nsError.code == NSFileWriteNoPermissionError {
      return true
    }
    if nsError.domain == NSPOSIXErrorDomain,
       nsError.code == Int(EPERM) || nsError.code == Int(EACCES) {
      return true
    }
    if nsError.domain == NSOSStatusErrorDomain,
       nsError.code == Int(errSecInteractionNotAllowed) || nsError.code == Int(errSecNotAvailable) {
      return true
    }
    return false
  }

  static func userMessage(for error: any Error, protectedDataAvailable: Bool) -> String? {
    isLockFailure(error, protectedDataAvailable: protectedDataAvailable) ? message : nil
  }
}
