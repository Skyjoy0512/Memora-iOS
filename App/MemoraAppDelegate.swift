import BackgroundTasks
import CloudKit
import UIKit
import UserNotifications

/// Receives CloudKit shares opened from the system — a link in Messages or Mail,
/// say — so a teammate's invitation lands in the app. Also receives taps on a
/// task reminder. It owns the model, so a background refresh that launches the
/// app without a window still has the records to work on.
@MainActor
final class MemoraAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  let model = MemoraAppRuntime.shared.model
  #if DEBUG
  private var watchImportDebugTimer: Timer?
  #endif

  /// Starts the location logger outside the view tree, so a background relaunch
  /// still receives location events. It does nothing unless the setting is on.
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    if application.isProtectedDataAvailable {
      Task.detached(priority: .utility) { KeychainStore.updateProtection() }
    }
    // Permission is requested only after the first recording sample is already
    // running, so the system prompt never delays or blocks capture.
    NotificationCenter.default.addObserver(
      self, selector: #selector(handleRecordingDidStartNotification),
      name: Notification.Name("memoraRecordingDidStart"), object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(handleProtectedDataDidBecomeAvailable),
      name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(handleWindowDidBecomeVisible(_:)),
      name: UIWindow.didBecomeVisibleNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(handleAppearancePreferenceChanged),
      name: UserDefaults.didChangeNotification, object: nil)
    // The Journal's automatic location logger is no longer started. Its stored
    // entries and any log files already written are kept and still imported.
    model.startWatchAudioImport()
    #if DEBUG
    watchImportDebugTimer = WatchImportDebugFixture.startWatcherIfRequested(on: model)
    #endif
    model.summaryBackgroundScheduler.registerContinuedProcessing()
    BGTaskScheduler.shared.register(forTaskWithIdentifier: MemoraModel.backgroundSummaryTaskID, using: .main) { [model] task in
      guard let task = task as? BGProcessingTask else { return }
      MainActor.assumeIsolated { model.handleBackgroundSummary(task) }
    }
    BGTaskScheduler.shared.register(forTaskWithIdentifier: WeeklyBackupService.taskIdentifier, using: .main) { [model] task in
      guard let refresh = task as? BGAppRefreshTask else { task.setTaskCompleted(success: false); return }
      let completion = BackgroundTaskCompletion()
      let work = Task { @MainActor in
        let done = await WeeklyBackupService.exportIfDue(model: model, force: true)
        completion.finish(done) { refresh.setTaskCompleted(success: $0) }
      }
      refresh.expirationHandler = {
        Task { @MainActor in
          WeeklyBackupService.cancelActiveExport()
          work.cancel()
          completion.finish(false) { refresh.setTaskCompleted(success: $0) }
        }
      }
    }
    // A job that survived a stop is queued again as soon as the app launches.
    model.scheduleBackgroundSummary()
    WeeklyBackupService.scheduleNext()
    return true
  }

  func application(
    _ application: UIApplication,
    userDidAcceptCloudKitShareWith metadata: CKShare.Metadata
  ) {
    Task { @MainActor in
      await CloudSharingService.shared.accept(metadata)
    }
  }

  @objc private func handleRecordingDidStartNotification() {
    Task { @MainActor in
      await RecordingNotificationScheduler.requestAuthorizationIfNeeded()
    }
  }

  @objc private func handleProtectedDataDidBecomeAvailable() {
    Task { @MainActor in
      ProtectedFileMigration.runIfNeeded()
      await model.resumeAfterProtectedDataAvailable()
    }
  }

  @objc private func handleWindowDidBecomeVisible(_ notification: Notification) {
    guard let window = notification.object as? UIWindow else { return }
    window.overrideUserInterfaceStyle = AppearancePreference.stored.userInterfaceStyle
  }

  @objc private func handleAppearancePreferenceChanged() {
    let style = AppearancePreference.stored.userInterfaceStyle
    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
      for window in scene.windows {
        if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
      }
    }
  }

  /// A tapped reminder carries the task's id, so the app can open its editor.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse
  ) async {
    let info = response.notification.request.content.userInfo
    // A recording alert opens the paused capture screen or the saved record.
    if RecordingNotificationScheduler.isRecordingNotice(info) {
      await MainActor.run { model.openRecordingFromNotification() }
      return
    }
    if let kind = info[DailyNotice.kindKey] as? String {
      await MainActor.run { model.openDailyNotice(kind) }
      return
    }
    if info[TaskCompletionNotifier.actionKey] as? String == "research",
       let rawID = info[TaskCompletionNotifier.researchIDKey] as? String,
       let reportID = UUID(uuidString: rawID) {
      await MainActor.run {
        model.selectedTab = .askAI
        AskAIHandoffCard.Store.shared.reportToOpen = ResearchPlan.ReportOpen(reportID: reportID, opensProgress: false)
      }
      return
    }
    if let rawID = info[TaskCompletionNotifier.meetingIDKey] as? String,
       let meetingID = UUID(uuidString: rawID) {
      await MainActor.run { model.openSavedMeeting(meetingID) }
      return
    }
    guard let id = TaskReminderScheduler.taskID(in: info) else { return }
    await MainActor.run {
      NotificationCenter.default.post(name: .taskReminderTapped, object: nil, userInfo: ["taskID": id])
    }
  }
}
