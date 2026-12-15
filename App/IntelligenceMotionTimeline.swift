import Foundation

/// Pure, deterministic envelope for the B — Flow lifecycle. Keeping the ramps
/// in values and dates makes cancellation, quick completion and exit re-entry
/// continuous without a per-frame timer or a jump back to zero.
struct IntelligenceMotionTimeline: Equatable, Sendable {
  enum Phase: String, Equatable, Sendable {
    case idle
    case entering
    case thinking
    case streaming
    case exiting
  }

  struct Ramp: Equatable, Sendable {
    var from: Double
    var to: Double
    var start: Date
    var end: Date

    static let zero = Ramp(from: 0, to: 0, start: .distantPast, end: .distantPast)

    func value(at date: Date) -> Double {
      guard end > start else { return to }
      let progress = min(max(date.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
      let eased = progress * progress * (3 - 2 * progress)
      return from + (to - from) * eased
    }

    func shifted(by seconds: TimeInterval) -> Ramp {
      var copy = self
      copy.start = start.addingTimeInterval(seconds)
      copy.end = end.addingTimeInterval(seconds)
      return copy
    }
  }

  struct Snapshot: Equatable, Sendable {
    var phase: Phase
    var intensity: Double
    var spread: Double
    var isRendering: Bool

    static let idle = Snapshot(phase: .idle, intensity: 0, spread: 0, isRendering: false)
  }

  private(set) var phase: Phase = .idle
  private(set) var phaseAfterEntering: Phase = .thinking
  private(set) var intensity: Ramp = .zero
  private(set) var spread: Ramp = .zero
  private(set) var enteringEnd: Date?
  private(set) var exitEnd: Date?

  private static let initialSpread = 0.18
  private static let streamingRetargetDuration: TimeInterval = 0.25

  func snapshot(at date: Date) -> Snapshot {
    guard phase != .idle else { return .idle }
    if phase == .entering, let enteringEnd, date >= enteringEnd {
      return Snapshot(
        phase: phaseAfterEntering,
        intensity: Self.clamp01(intensity.value(at: date)),
        spread: Self.clamp01(spread.value(at: date)),
        isRendering: true
      )
    }
    if phase == .exiting, let exitEnd, date >= exitEnd {
      return .idle
    }
    return Snapshot(
      phase: phase,
      intensity: Self.clamp01(intensity.value(at: date)),
      spread: Self.clamp01(spread.value(at: date)),
      isRendering: true
    )
  }

  mutating func apply(_ activity: IntelligenceMotionActivity,
                      configuration: IntelligenceMotionConfiguration,
                      at date: Date) {
    settle(at: date)
    switch activity {
    case .idle:
      applyIdle(configuration: configuration, at: date)
    case .thinking:
      applyThinking(configuration: configuration, at: date)
    case .streaming:
      applyStreaming(configuration: configuration, at: date)
    }
  }

  mutating func retargetStreaming(configuration: IntelligenceMotionConfiguration, at date: Date) {
    settle(at: date)
    let target = Self.clamp01(configuration.streamingIntensity)
    if phase == .entering, phaseAfterEntering == .streaming {
      let current = Self.clamp01(intensity.value(at: date))
      guard abs(current - target) > 0.0005 else { return }
      intensity = Ramp(from: current, to: target, start: date,
        end: date.addingTimeInterval(Self.streamingRetargetDuration))
    } else if phase == .streaming {
      let current = Self.clamp01(intensity.value(at: date))
      guard abs(current - target) > 0.0005 else { return }
      intensity = Ramp(from: current, to: target, start: date,
        end: date.addingTimeInterval(Self.streamingRetargetDuration))
    }
  }

  /// Freezes every ramp while the Lab preview clock is paused.
  mutating func shift(by seconds: TimeInterval) {
    guard phase != .idle, seconds.isFinite, seconds != 0 else { return }
    intensity = intensity.shifted(by: seconds)
    spread = spread.shifted(by: seconds)
    enteringEnd = enteringEnd?.addingTimeInterval(seconds)
    exitEnd = exitEnd?.addingTimeInterval(seconds)
  }

  mutating func settle(at date: Date) {
    if phase == .entering, let enteringEnd, date >= enteringEnd {
      phase = phaseAfterEntering
      self.enteringEnd = nil
    }
    if phase == .exiting, let exitEnd, date >= exitEnd {
      resetToIdle()
    }
  }

  mutating func resetToIdle() {
    phase = .idle
    phaseAfterEntering = .thinking
    intensity = .zero
    spread = .zero
    enteringEnd = nil
    exitEnd = nil
  }

  private mutating func applyIdle(configuration: IntelligenceMotionConfiguration, at date: Date) {
    guard phase != .idle, phase != .exiting else { return }
    let currentIntensity = Self.clamp01(intensity.value(at: date))
    let currentSpread = Self.clamp01(spread.value(at: date))
    // A refusal or instant result before the first frame should not leave a
    // visible tick or start a pointless render loop.
    if phase == .entering && currentIntensity <= 0.0005 {
      resetToIdle()
      return
    }
    let duration = max(0.05, configuration.exitDuration)
    phase = .exiting
    enteringEnd = nil
    let end = date.addingTimeInterval(duration)
    intensity = Ramp(from: currentIntensity, to: 0, start: date, end: end)
    spread = Ramp(from: currentSpread, to: currentSpread, start: date, end: end)
    exitEnd = end
  }

  private mutating func applyThinking(configuration: IntelligenceMotionConfiguration, at date: Date) {
    switch phase {
    case .idle:
      startEntering(target: 1, phaseAfter: .thinking, configuration: configuration, at: date)
    case .entering:
      if phaseAfterEntering == .thinking { return }
      let current = Self.clamp01(intensity.value(at: date))
      let duration = recoveryDuration(intensity: current, configuration: configuration)
      phaseAfterEntering = .thinking
      intensity = Ramp(from: current, to: 1, start: date, end: date.addingTimeInterval(duration))
      if let enteringEnd {
        self.enteringEnd = max(enteringEnd, intensity.end)
      }
    case .thinking:
      return
    case .streaming:
      let current = Self.clamp01(intensity.value(at: date))
      let currentSpread = Self.clamp01(spread.value(at: date))
      let duration = max(0.32, configuration.entryDuration * 0.65)
      phase = .thinking
      enteringEnd = nil
      exitEnd = nil
      intensity = Ramp(from: current, to: 1, start: date, end: date.addingTimeInterval(duration))
      spread = Ramp(from: currentSpread, to: 1, start: date, end: date.addingTimeInterval(duration))
    case .exiting:
      let current = Self.clamp01(intensity.value(at: date))
      let currentSpread = Self.clamp01(spread.value(at: date))
      let duration = recoveryDuration(intensity: current, configuration: configuration)
      phase = .entering
      phaseAfterEntering = .thinking
      exitEnd = nil
      intensity = Ramp(from: current, to: 1, start: date, end: date.addingTimeInterval(duration))
      spread = Ramp(from: currentSpread, to: 1, start: date, end: date.addingTimeInterval(duration))
      enteringEnd = max(intensity.end, spread.end)
    }
  }

  private mutating func applyStreaming(configuration: IntelligenceMotionConfiguration, at date: Date) {
    let target = Self.clamp01(configuration.streamingIntensity)
    switch phase {
    case .idle:
      startEntering(target: target, phaseAfter: .streaming, configuration: configuration, at: date)
    case .entering:
      if phaseAfterEntering == .streaming { return }
      let current = Self.clamp01(intensity.value(at: date))
      phaseAfterEntering = .streaming
      let duration = max(0.32, configuration.entryDuration)
      intensity = Ramp(from: current, to: target, start: date, end: date.addingTimeInterval(duration))
    case .thinking:
      let current = Self.clamp01(intensity.value(at: date))
      let currentSpread = Self.clamp01(spread.value(at: date))
      let duration = max(0.45, configuration.entryDuration)
      phase = .streaming
      enteringEnd = nil
      exitEnd = nil
      intensity = Ramp(from: current, to: target, start: date, end: date.addingTimeInterval(duration))
      spread = Ramp(from: currentSpread, to: 1, start: date, end: date.addingTimeInterval(duration))
    case .streaming:
      return
    case .exiting:
      let current = Self.clamp01(intensity.value(at: date))
      let currentSpread = Self.clamp01(spread.value(at: date))
      let duration = recoveryDuration(intensity: current, configuration: configuration)
      phase = .entering
      phaseAfterEntering = .streaming
      exitEnd = nil
      intensity = Ramp(from: current, to: target, start: date, end: date.addingTimeInterval(duration))
      spread = Ramp(from: currentSpread, to: 1, start: date, end: date.addingTimeInterval(duration))
      enteringEnd = max(intensity.end, spread.end)
    }
  }

  private mutating func startEntering(target: Double, phaseAfter: Phase,
                                      configuration: IntelligenceMotionConfiguration, at date: Date) {
    let duration = max(0.05, configuration.entryDuration)
    phase = .entering
    phaseAfterEntering = phaseAfter
    exitEnd = nil
    let end = date.addingTimeInterval(duration)
    intensity = Ramp(from: 0, to: target, start: date, end: end)
    spread = Ramp(from: Self.initialSpread, to: 1, start: date, end: end)
    enteringEnd = end
  }

  private func recoveryDuration(intensity: Double, configuration: IntelligenceMotionConfiguration) -> TimeInterval {
    let remaining = max(0, 1 - Self.clamp01(intensity))
    return min(configuration.entryDuration, max(0.32, configuration.entryDuration * remaining + 0.12))
  }

  private static func clamp01(_ value: Double) -> Double {
    guard value.isFinite else { return 0 }
    return min(max(value, 0), 1)
  }
}
