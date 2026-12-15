import Foundation
import Observation

/// Owns the B — Flow envelope and motion clock without a display link. A single
/// TimelineView reads snapshots while active; this controller only changes
/// ramps on state changes and schedules one cleanup task for the exit tail.
@MainActor
@Observable
final class IntelligenceMotionController {
  private(set) var configuration: IntelligenceMotionConfiguration
  private(set) var currentActivity: IntelligenceMotionActivity = .idle
  private(set) var isEffectRunning = false
  private(set) var isPreviewPaused = false

  @ObservationIgnored private var timeline = IntelligenceMotionTimeline()
  @ObservationIgnored private var pausedAt: Date?
  @ObservationIgnored private var exitTask: Task<Void, Never>?
  @ObservationIgnored private var exitGeneration = UUID()
  @ObservationIgnored private var motionAnchor: Date?
  @ObservationIgnored private var motionOffset: Double = 0

  init(configuration: IntelligenceMotionConfiguration = .init()) {
    var initial = configuration
    initial.clamp()
    self.configuration = initial
  }

  func snapshot(at date: Date = .now) -> IntelligenceMotionTimeline.Snapshot {
    timeline.snapshot(at: evaluationDate(for: date))
  }

  func motionTime(at date: Date = .now) -> Float {
    Float(rawMotionTime(at: evaluationDate(for: date)))
  }

  /// A paused Lab preview evaluates every ramp and shader parameter at the
  /// frozen date, so no continuous rendering is needed to hold the frame.
  func evaluationDate(for wallDate: Date) -> Date {
    isPreviewPaused ? (pausedAt ?? wallDate) : wallDate
  }

  func apply(_ activity: IntelligenceMotionActivity, at date: Date = .now) {
    if isPreviewPaused { resume(at: date) }
    timeline.settle(at: date)
    if activity == .idle {
      currentActivity = .idle
      timeline.apply(.idle, configuration: configuration, at: date)
      if timeline.phase == .idle {
        cancelExitTask()
        isEffectRunning = false
        return
      }
      isEffectRunning = true
      scheduleExitTask(at: date)
      return
    }
    let wasIdle = timeline.phase == .idle
    if wasIdle {
      motionAnchor = date
      motionOffset = 0
    }
    cancelExitTask()
    currentActivity = activity
    timeline.apply(activity, configuration: configuration, at: date)
    isEffectRunning = timeline.phase != .idle
  }

  func restart(at date: Date = .now) {
    cancelExitTask()
    isPreviewPaused = false
    pausedAt = nil
    timeline = IntelligenceMotionTimeline()
    motionAnchor = date
    motionOffset = 0
    currentActivity = .thinking
    timeline.apply(.thinking, configuration: configuration, at: date)
    isEffectRunning = true
  }

  func pause(at date: Date = .now) {
    guard !isPreviewPaused, isEffectRunning else { return }
    cancelExitTask()
    pausedAt = date
    isPreviewPaused = true
  }

  func resume(at date: Date = .now) {
    guard isPreviewPaused else { return }
    let frozenAt = pausedAt ?? date
    let delta = max(0, date.timeIntervalSince(frozenAt))
    timeline.shift(by: delta)
    if let anchor = motionAnchor {
      motionAnchor = anchor.addingTimeInterval(delta)
    }
    pausedAt = nil
    isPreviewPaused = false
    if timeline.phase == .exiting {
      scheduleExitTask(at: date)
    }
  }

  func updateConfiguration(_ change: (inout IntelligenceMotionConfiguration) -> Void, at date: Date = .now) {
    let evaluation = evaluationDate(for: date)
    let oldSpeed = configuration.motionSpeed
    let currentTime = rawMotionTime(at: evaluation)
    var updated = configuration
    change(&updated)
    updated.clamp()
    configuration = updated
    if abs(updated.motionSpeed - oldSpeed) > 0.000_001 {
      motionAnchor = evaluation
      motionOffset = currentTime
    }
    timeline.settle(at: evaluation)
    timeline.retargetStreaming(configuration: updated, at: evaluation)
    if timeline.phase == .idle, isEffectRunning {
      cancelExitTask()
      isEffectRunning = false
      currentActivity = .idle
      isPreviewPaused = false
      pausedAt = nil
    }
  }

  func resetConfiguration(at date: Date = .now) {
    updateConfiguration({ $0 = IntelligenceMotionConfiguration() }, at: date)
  }

  private func rawMotionTime(at evaluation: Date) -> Double {
    guard let motionAnchor else { return 0 }
    let elapsed = max(0, evaluation.timeIntervalSince(motionAnchor))
    return motionOffset + elapsed * configuration.motionSpeed
  }

  private func scheduleExitTask(at date: Date) {
    exitTask?.cancel()
    guard !isPreviewPaused, timeline.phase == .exiting, let exitEnd = timeline.exitEnd else { return }
    let evaluation = evaluationDate(for: date)
    let remaining = max(0, exitEnd.timeIntervalSince(evaluation))
    let generation = UUID()
    exitGeneration = generation
    exitTask = Task { @MainActor [weak self] in
      if remaining > 0 {
        do {
          try await Task.sleep(for: .seconds(remaining))
        } catch {
          return
        }
      }
      guard !Task.isCancelled, let self, self.exitGeneration == generation else { return }
      self.completeExit()
    }
  }

  private func cancelExitTask() {
    exitGeneration = UUID()
    exitTask?.cancel()
    exitTask = nil
  }

  private func completeExit() {
    let now = Date.now
    if timeline.phase == .exiting, let exitEnd = timeline.exitEnd, now < exitEnd {
      scheduleExitTask(at: now)
      return
    }
    timeline.resetToIdle()
    cancelExitTask()
    isEffectRunning = false
    currentActivity = .idle
    isPreviewPaused = false
    pausedAt = nil
    motionAnchor = nil
    motionOffset = 0
  }
}
