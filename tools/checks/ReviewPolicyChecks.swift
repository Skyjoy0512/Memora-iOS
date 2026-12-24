import Foundation

@main
struct ReviewPolicyChecks {
  static func main() {
    // A-1 partial marker handling
    precondition(SummaryStreamingPreview.visible("今日の") == "今日の")
    precondition(SummaryStreamingPreview.visible("本文\n<memora-data>{\"a\":1}") == "本文")
    for partial in ["<", "<m", "<memo", "<memora-dat", "<memora-data"] {
      precondition(SummaryStreamingPreview.visible("本文\n" + partial) == "本文", partial)
    }
    precondition(SummaryStreamingPreview.visible("本文 <memo は通常の語") == "本文 <memo は通常の語")

    // A-4 manual pause vs interruption pause
    precondition(RecordingInterruptionPolicy.shouldMarkPausedByInterruption(wasPaused: false))
    precondition(!RecordingInterruptionPolicy.shouldMarkPausedByInterruption(wasPaused: true))
    precondition(RecordingInterruptionPolicy.shouldAutoResume(
      pausedByInterruption: true, shouldResume: true, isForeground: true,
      isRecording: true, isRecordingPaused: true))
    precondition(!RecordingInterruptionPolicy.shouldAutoResume(
      pausedByInterruption: false, shouldResume: true, isForeground: true,
      isRecording: true, isRecordingPaused: true), "Manual pause must not auto-resume")
    precondition(!RecordingInterruptionPolicy.shouldAutoResume(
      pausedByInterruption: true, shouldResume: true, isForeground: false,
      isRecording: true, isRecordingPaused: true))
    precondition(!RecordingInterruptionPolicy.shouldAutoResume(
      pausedByInterruption: true, shouldResume: false, isForeground: true,
      isRecording: true, isRecordingPaused: true))
    precondition(!RecordingInterruptionPolicy.shouldNotifyStillPaused(
      pausedByInterruption: false, isRecordingPaused: true), "Manual pause must not show interruption alert")
    precondition(RecordingInterruptionPolicy.shouldNotifyStillPaused(
      pausedByInterruption: true, isRecordingPaused: true))

    // A-5 share result
    precondition(!BackupShareResult.shouldRecord(completed: false, isBackup: true))
    precondition(BackupShareResult.shouldRecord(completed: true, isBackup: true))
    precondition(!BackupShareResult.shouldRecord(completed: true, isBackup: false))
    print("ReviewPolicyChecks: passed (streaming marker prefix, manual vs interruption pause, share completion)")
  }
}
