import SwiftUI

/// A press previews the lens. Only the release commits navigation.
@MainActor @Observable
final class RootTabInteraction {
  enum Phase: Equatable {
    case idle
    case touchPending(RootTab)
    case holding(RootTab)
    case dragging(x: CGFloat, stretch: CGFloat)
  }

  enum Commit {
    case tab(RootTab)
  }

  private(set) var phase: Phase = .idle

  @ObservationIgnored private var barFrame = CGRect.zero
  @ObservationIgnored private var start = CGPoint.zero
  @ObservationIgnored private var last = CGPoint.zero
  @ObservationIgnored private var lastTimestamp: TimeInterval = 0
  @ObservationIgnored private var holdTask: Task<Void, Never>?
  @ObservationIgnored private var reduceMotion = false

  private let drift: CGFloat = 10
  private let returnMargin: CGFloat = 12

  func begin(
    at point: CGPoint, in frame: CGRect, timestamp: TimeInterval,
    reduceMotion: Bool
  ) {
    cancel()
    guard frame.width > 0, frame.contains(point) else { return }
    self.reduceMotion = reduceMotion
    barFrame = frame
    start = point
    last = point
    lastTimestamp = timestamp
    let tab = tab(at: point.x)
    phase = .touchPending(tab)
    holdTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(150))
      guard !Task.isCancelled, let self, self.phase == .touchPending(tab) else { return }
      self.animate { self.phase = .holding(tab) }
    }
  }

  func move(to point: CGPoint, timestamp: TimeInterval) {
    let elapsed = max(1.0 / 120, timestamp - lastTimestamp)
    let speed = abs(point.x - last.x) / elapsed
    defer {
      last = point
      lastTimestamp = timestamp
    }
    switch phase {
    case .idle:
      return
    case .touchPending(let tab), .holding(let tab):
      let dx = abs(point.x - start.x)
      let dy = abs(point.y - start.y)
      if dx > dy, isNearBar(point), dx > drift || tab != self.tab(at: point.x) {
        holdTask?.cancel()
        updateDrag(to: point, speed: speed, startDrag: true)
      } else if dy > drift, dy >= dx {
        cancel()
      }
    case .dragging:
      updateDrag(to: point, speed: speed, startDrag: false)
    }
  }

  func end(at point: CGPoint) -> Commit? {
    stopTimers()
    let result: Commit?
    switch phase {
    case .idle:
      return nil
    case .touchPending(let tab), .holding(let tab):
      result = barFrame.contains(point) ? .tab(tab) : nil
    case .dragging:
      result = barFrame.insetBy(dx: -returnMargin, dy: -returnMargin).contains(point)
        ? .tab(tab(at: point.x)) : nil
    }
    cancel()
    return result
  }

  func cancel() {
    stopTimers()
    if phase != .idle { animate { phase = .idle } }
  }

  private var pitch: CGFloat { barFrame.width / CGFloat(RootTab.allCases.count) }

  private func tab(at x: CGFloat) -> RootTab {
    let position = max(0, min(CGFloat(RootTab.allCases.count - 1), (x - barFrame.minX) / pitch))
    return RootTab.allCases[Int(position)]
  }

  private func isNearBar(_ point: CGPoint) -> Bool {
    barFrame.insetBy(dx: -returnMargin, dy: -returnMargin).contains(point)
  }

  private func updateDrag(to point: CGPoint, speed: CGFloat, startDrag: Bool) {
    let x = point.x - barFrame.minX
    let edge = min(max(x, pitch / 2), barFrame.width - pitch / 2)
    let overrun = x - edge
    let resisted = overrun / (2 + abs(overrun) / 12)
    let stretch = min(18, speed * 0.012 + abs(resisted) * 0.6)
    let fraction = (edge + resisted) / barFrame.width
    let next = Phase.dragging(x: fraction, stretch: stretch)
    if startDrag { animate { phase = next } }
    else if phase != next { phase = next }
  }

  private func stopTimers() {
    holdTask?.cancel()
    holdTask = nil
  }

  private func animate(_ updates: () -> Void) {
    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.18), updates)
  }
}
