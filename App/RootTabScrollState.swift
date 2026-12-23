import Foundation
import Observation
import SwiftUI

/// Tracks how far the root footer has collapsed while the active root surface
/// scrolls. `collapseProgress` is continuous (0 = full footer, 1 = composer
/// only); interaction and accessibility switch only after settling.
@MainActor
@Observable
final class RootTabScrollState {
  private(set) var collapseProgress: CGFloat = 0
  private(set) var isCollapsed = false
  @ObservationIgnored private var activeDriver: UUID?
  @ObservationIgnored private var lastDistance: CGFloat?
  @ObservationIgnored private var settleTask: Task<Void, Never>?
  @ObservationIgnored private var allowsCollapse = true

  func setCollapseEnabled(_ enabled: Bool) {
    allowsCollapse = enabled
    if !enabled { reset() }
  }

  func setDriving(_ id: UUID, _ driving: Bool) {
    guard allowsCollapse else {
      reset()
      return
    }
    if driving {
      guard activeDriver != id else { return }
      settleTask?.cancel()
      settleTask = nil
      activeDriver = id
      lastDistance = nil
    } else if activeDriver == id {
      activeDriver = nil
      lastDistance = nil
      settle()
    }
  }

  func scrollChanged(id: UUID, distanceFromTop: CGFloat, maxDistance: CGFloat) {
    guard allowsCollapse, activeDriver == id else { return }
    let distance = max(0, distanceFromTop)
    guard let previous = lastDistance else {
      lastDistance = distance
      if distance <= RootTabScrollCollapse.topRevealDistance {
        collapseProgress = 0
      } else if !RootTabScrollCollapse.canCollapse(maxDistance: maxDistance) {
        collapseProgress = 0
      }
      return
    }
    let delta = distance - previous
    guard abs(delta) > 0.01 else { return }
    lastDistance = distance
    if let next = RootTabScrollCollapse.progress(
      current: collapseProgress,
      delta: delta,
      distanceFromTop: distance,
      previousDistance: previous,
      maxDistance: maxDistance
    ) {
      collapseProgress = next
    }
  }

  func reset() {
    settleTask?.cancel()
    settleTask = nil
    collapseProgress = 0
    isCollapsed = false
    activeDriver = nil
    lastDistance = nil
  }

  /// Reads the displayed value for the small bottom chrome views. Reduce Motion
  /// uses the settled state instead of following the scroll position.
  func displayProgress(reduceMotion: Bool) -> CGFloat {
    reduceMotion ? (isCollapsed ? 1 : 0) : collapseProgress
  }

  private func settle() {
    let target = RootTabScrollCollapse.settleTarget(for: collapseProgress)
    guard collapseProgress != target else {
      collapseProgress = target
      isCollapsed = target == 1
      return
    }
    let start = collapseProgress
    let startTime = Date()
    settleTask?.cancel()
    settleTask = Task { @MainActor [weak self] in
      while !Task.isCancelled {
        guard let self else { return }
        let elapsed = Date().timeIntervalSince(startTime)
        let fraction = min(max(elapsed / RootTabScrollCollapse.settleDuration, 0), 1)
        let eased = 1 - pow(1 - fraction, 3)
        self.collapseProgress = start + (target - start) * eased
        if fraction >= 1 { break }
        try? await Task.sleep(for: .milliseconds(16))
      }
      guard let self, !Task.isCancelled else { return }
      self.collapseProgress = target
      self.isCollapsed = target == 1
      self.settleTask = nil
    }
  }
}
