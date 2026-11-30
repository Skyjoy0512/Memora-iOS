import SwiftUI

/// A press previews the lens. Only the release or a menu action commits navigation.
@MainActor @Observable
final class RootTabInteraction {
  enum Phase: Equatable {
    case idle
    case touchPending(RootTab)
    case holding(RootTab)
    case dragging(x: CGFloat, stretch: CGFloat)
    case menuTracking(RootTab)
    case menuPresented(RootTab)

    var menuTab: RootTab? {
      switch self {
      case .menuTracking(let tab), .menuPresented(let tab): tab
      default: nil
      }
    }
  }

  enum Commit {
    case tab(RootTab)
    case action(RootTabQuickAction)
  }

  private(set) var phase: Phase = .idle
  private(set) var highlightedAction: RootTabQuickAction?
  private(set) var menuLean = CGSize.zero
  @ObservationIgnored var menuBounds = CGRect.zero
  @ObservationIgnored var actionFrames: [RootTabQuickAction: CGRect] = [:]

  @ObservationIgnored private var barFrame = CGRect.zero
  @ObservationIgnored private var start = CGPoint.zero
  @ObservationIgnored private var last = CGPoint.zero
  @ObservationIgnored private var lastTimestamp: TimeInterval = 0
  @ObservationIgnored private var dwellPoint = CGPoint.zero
  @ObservationIgnored private var canOpen: ((RootTab) -> Bool)?
  @ObservationIgnored private var holdTask: Task<Void, Never>?
  @ObservationIgnored private var menuTask: Task<Void, Never>?
  @ObservationIgnored private var reduceMotion = false

  private let drift: CGFloat = 10
  private let returnMargin: CGFloat = 12

  func begin(
    at point: CGPoint, in frame: CGRect, timestamp: TimeInterval,
    reduceMotion: Bool, canOpen: @escaping (RootTab) -> Bool
  ) {
    cancel()
    guard frame.width > 0, frame.contains(point) else { return }
    self.reduceMotion = reduceMotion
    barFrame = frame
    self.canOpen = canOpen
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
    scheduleMenu(for: tab, at: point)
  }

  func move(to point: CGPoint, timestamp: TimeInterval) {
    let elapsed = max(1.0 / 120, timestamp - lastTimestamp)
    let speed = abs(point.x - last.x) / elapsed
    defer {
      last = point
      lastTimestamp = timestamp
    }
    switch phase {
    case .idle, .menuPresented:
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
    case .menuTracking(let tab):
      if isNearBar(point), abs(point.x - center(of: tab)) > pitch / 2 + returnMargin {
        clearHighlight()
        updateDrag(to: point, speed: speed, startDrag: true)
      } else {
        let action = action(at: point, for: tab)
        if highlightedAction != action {
          highlightedAction = action
          if action != nil { InteractionFeedback.shared.send(.selection) }
        }
        followMenuEdge(at: point)
      }
    }
  }

  func end(at point: CGPoint) -> Commit? {
    stopTimers()
    let result: Commit?
    switch phase {
    case .idle, .menuPresented:
      return nil
    case .menuTracking(let tab):
      if let action = action(at: point, for: tab) {
        result = .action(action)
      } else if CGRect(
        x: center(of: tab) - pitch / 2,
        y: barFrame.minY - 53,
        width: pitch,
        height: barFrame.height + 53
      ).contains(point) {
        clearHighlight()
        phase = .menuPresented(tab)
        return nil
      } else {
        result = nil
      }
    case .touchPending(let tab), .holding(let tab):
      result = barFrame.contains(point) ? .tab(tab) : nil
    case .dragging:
      result = barFrame.insetBy(dx: -returnMargin, dy: -returnMargin).contains(point)
        ? .tab(tab(at: point.x)) : nil
    }
    cancel()
    return result
  }

  func openMenu(for tab: RootTab, reduceMotion: Bool) {
    cancel()
    self.reduceMotion = reduceMotion
    resetMenuGeometry()
    animate { phase = .menuPresented(tab) }
  }

  func take(_ action: RootTabQuickAction) -> Bool {
    // A second finger cannot trigger a button while the first owns the menu.
    guard phase == .menuPresented(action.tab) else { return false }
    cancel()
    return true
  }

  func cancel() {
    stopTimers()
    canOpen = nil
    clearHighlight()
    if menuLean != .zero {
      withAnimation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.25)) { menuLean = .zero }
    }
    if phase != .idle { animate { phase = .idle } }
  }

  private var pitch: CGFloat { barFrame.width / CGFloat(RootTab.allCases.count) }

  private func tab(at x: CGFloat) -> RootTab {
    let position = max(0, min(CGFloat(RootTab.allCases.count - 1), (x - barFrame.minX) / pitch))
    return RootTab.allCases[Int(position)]
  }

  private func center(of tab: RootTab) -> CGFloat {
    let index = RootTab.allCases.firstIndex(of: tab) ?? 0
    return barFrame.minX + (CGFloat(index) + 0.5) * pitch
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

    let hoveredTab = tab(at: point.x)
    if startDrag || hoveredTab != tab(at: dwellPoint.x) || abs(point.x - dwellPoint.x) > drift
      || abs(point.y - dwellPoint.y) > drift {
      scheduleMenu(for: hoveredTab, at: point)
    }
  }

  private func scheduleMenu(for tab: RootTab, at point: CGPoint) {
    menuTask?.cancel()
    dwellPoint = point
    guard canOpen?(tab) == true, isNearBar(point) else { return }
    menuTask = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(500))
      guard !Task.isCancelled, let self, self.canOpen?(tab) == true else { return }
      self.resetMenuGeometry()
      self.animate { self.phase = .menuTracking(tab) }
      InteractionFeedback.shared.send(.tap)
    }
  }

  private func action(at point: CGPoint, for tab: RootTab) -> RootTabQuickAction? {
    guard menuBounds != .zero,
          point.x >= menuBounds.minX, point.x <= menuBounds.maxX,
          point.y >= menuBounds.minY - 44, point.y <= menuBounds.maxY else { return nil }
    let frames = actionFrames.filter { $0.key.tab == tab }
    guard let top = frames.values.map(\.minY).min() else { return nil }
    // The reference keeps the first row chosen while the finger is in the
    // 44pt band between it and the raised lens.
    let adjusted = point.y < top && point.y >= top - 44
      ? CGPoint(x: point.x, y: top + 0.5)
      : point
    return frames.first { $0.value.contains(adjusted) }?.key
  }

  private func resetMenuGeometry() {
    menuBounds = .zero
    actionFrames.removeAll(keepingCapacity: true)
    menuLean = .zero
  }

  /// The panel leans against the finger when it is dragged past an edge, and
  /// stretches slightly, as the reference menu does.
  private func followMenuEdge(at point: CGPoint) {
    guard menuBounds != .zero else { return }
    let outWidth = min(point.x - menuBounds.minX, 0) + max(point.x - menuBounds.maxX, 0)
    let outHeight = min(point.y - menuBounds.minY, 0)
    func resisted(_ distance: CGFloat) -> CGFloat {
      (1 - 1 / (abs(distance) * 0.55 / 12 + 1)) * 12 * (distance < 0 ? -1 : 1)
    }
    let next = CGSize(width: resisted(outWidth), height: resisted(outHeight))
    if next != menuLean {
      withAnimation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.25)) { menuLean = next }
    }
  }

  private func clearHighlight() {
    if highlightedAction != nil { highlightedAction = nil }
  }

  private func stopTimers() {
    holdTask?.cancel()
    holdTask = nil
    menuTask?.cancel()
    menuTask = nil
  }

  private func animate(_ updates: () -> Void) {
    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.18), updates)
  }
}
