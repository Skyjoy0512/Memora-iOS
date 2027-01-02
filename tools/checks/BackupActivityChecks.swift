import Foundation
import Security

@main
@MainActor
enum BackupActivityChecks {
  enum SampleError: Error { case failed }

  static func main() async throws {
    BackupIdleTimer.resetForChecks()
    BackupIdleTimer.isIdleTimerDisabledOverride = false
    var observedDuringWork = false
    let value = await BackupIdleTimer.run {
      observedDuringWork = BackupIdleTimer.isIdleTimerDisabled
      return 7
    }
    precondition(value == 7 && observedDuringWork, "idle timer must be disabled during work")
    precondition(!BackupIdleTimer.isIdleTimerDisabled, "idle timer must be restored after success")

    // A previously disabled idle timer stays disabled.
    BackupIdleTimer.isIdleTimerDisabledOverride = true
    await BackupIdleTimer.run { precondition(BackupIdleTimer.isIdleTimerDisabled) }
    precondition(BackupIdleTimer.isIdleTimerDisabled, "previous idle timer value was not restored")

    // Failure restores the original value.
    BackupIdleTimer.isIdleTimerDisabledOverride = false
    do {
      try await BackupIdleTimer.run { throw SampleError.failed }
      preconditionFailure("error was swallowed")
    } catch SampleError.failed {}
    precondition(!BackupIdleTimer.isIdleTimerDisabled, "idle timer must be restored after failure")

    // Cancellation restores the original value.
    let cancelled = Task { @MainActor in
      withUnsafeCurrentTask { $0?.cancel() }
      try await BackupIdleTimer.run {
        precondition(BackupIdleTimer.isIdleTimerDisabled)
        try Task.checkCancellation()
      }
    }
    do {
      try await cancelled.value
      preconditionFailure("cancellation was swallowed")
    } catch is CancellationError {}
    precondition(!BackupIdleTimer.isIdleTimerDisabled, "idle timer must be restored after cancellation")

    // Overlapping work keeps the screen awake until the last piece finishes.
    await BackupIdleTimer.run {
      precondition(BackupIdleTimer.isIdleTimerDisabled)
      await BackupIdleTimer.run {
        precondition(BackupIdleTimer.isIdleTimerDisabled)
      }
      precondition(BackupIdleTimer.isIdleTimerDisabled, "nested work restored the idle timer too early")
    }
    precondition(!BackupIdleTimer.isIdleTimerDisabled, "idle timer must be restored after nested work")

    // Lock interruption classification and the exact guidance copy.
    let expected = "画面がロックされたため止まりました。ロックを解除して、もう一度お試しください。"
    precondition(BackupLockFailure.message == expected)
    let readPermission = NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)
    let writePermission = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError)
    precondition(BackupLockFailure.isLockFailure(readPermission, protectedDataAvailable: false))
    precondition(BackupLockFailure.userMessage(for: readPermission, protectedDataAvailable: false) == expected)
    precondition(BackupLockFailure.isLockFailure(SampleError.failed, protectedDataAvailable: false),
                 "a failure while protected data is unavailable is a lock interruption")
    precondition(!BackupLockFailure.isLockFailure(SampleError.failed, protectedDataAvailable: true))
    precondition(!BackupLockFailure.isLockFailure(CancellationError(), protectedDataAvailable: false))
    precondition(BackupLockFailure.isLockFailure(readPermission, protectedDataAvailable: true))
    precondition(BackupLockFailure.isLockFailure(writePermission, protectedDataAvailable: true))
    precondition(BackupLockFailure.isLockFailure(NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM)),
                                                 protectedDataAvailable: true))
    precondition(BackupLockFailure.isLockFailure(NSError(domain: NSPOSIXErrorDomain, code: Int(EACCES)),
                                                 protectedDataAvailable: true))
    precondition(BackupLockFailure.isLockFailure(NSError(domain: NSOSStatusErrorDomain,
                                                          code: Int(errSecInteractionNotAllowed)),
                                                 protectedDataAvailable: true))
    precondition(!BackupLockFailure.isLockFailure(NSError(domain: NSCocoaErrorDomain,
                                                           code: NSFileReadNoSuchFileError),
                                                  protectedDataAvailable: true))
    precondition(BackupLockFailure.userMessage(for: NSError(domain: NSCocoaErrorDomain,
                                                             code: NSFileReadNoSuchFileError),
                                                protectedDataAvailable: true) == nil)

    BackupIdleTimer.resetForChecks()
    print("BackupActivityChecks: PASS; idle timer disabled only during work and restored on success/failure/cancellation/nesting, lock failure classification and exact guidance copy")
  }
}
