import Foundation
import Observation
import QuartzCore

/// Tracks how far the root footer has collapsed while the active root surface
/// scrolls. `collapseProgress` is continuous (0 = full footer, 1 = composer
/// only); interaction and accessibility switch only after settling.
@MainActor
@Observable
final class RootTabScrollState {
  private(set) var collapseProgress: CGFloat = 0
  private(set) var isCollapsed = false
  @ObservationIgnored private var activeDriver: UUID?
  @ObservationIgnored private var visibleDrivers: Set<UUID> = []
  /// The list that moved the footer last. Only it may bring the footer back:
  /// a list behind it also reports changes, such as its bottom margin.
  @ObservationIgnored private var lastDriver: UUID?
  /// Decided at the first movement of a gesture and kept until it has settled.
  @ObservationIgnored private var gestureCanCollapse: Bool?
  @ObservationIgnored private var lastDistance: CGFloat?
  @ObservationIgnored private var displayLink: CADisplayLink?
  @ObservationIgnored private var displayLinkProxy: DisplayLinkProxy?
  @ObservationIgnored private var settleStart: CFTimeInterval = 0
  @ObservationIgnored private var settleFrom: CGFloat = 0
  @ObservationIgnored private var settleTo: CGFloat = 0
  @ObservationIgnored private var allowsCollapse = true

  func setCollapseEnabled(_ enabled: Bool) {
    allowsCollapse = enabled
    if !enabled { reset() }
  }

  func setVisible(_ id: UUID, _ visible: Bool) {
    if visible {
      visibleDrivers.insert(id)
    } else {
      visibleDrivers.remove(id)
      if lastDriver == id { lastDriver = nil }
      if activeDriver == id {
        activeDriver = nil
        lastDistance = nil
        stopDisplayLink()
      }
    }
  }

  func setDriving(_ id: UUID, _ driving: Bool) {
    guard allowsCollapse else {
      reset()
      return
    }
    if driving {
      visibleDrivers.insert(id)
      if let activeDriver, activeDriver != id {
        self.activeDriver = nil
        lastDistance = nil
      }
      // Touching during a settle stops it at the current value.
      stopDisplayLink()
      if activeDriver != id { gestureCanCollapse = nil }
      activeDriver = id
      lastDriver = id
      lastDistance = nil
    } else if activeDriver == id {
      let nearTop = (lastDistance ?? .greatestFiniteMagnitude) <= RootTabScrollCollapse.topRevealDistance
      activeDriver = nil
      gestureCanCollapse = nil
      lastDistance = nil
      if nearTop { startSettle(to: 0) } else { settle() }
    }
  }

  func scrollChanged(id: UUID, distanceFromTop: CGFloat, maxDistance: CGFloat) {
    guard allowsCollapse, visibleDrivers.contains(id) else { return }
    guard activeDriver == id || (activeDriver == nil && (lastDriver == nil || lastDriver == id)) else { return }
    let distance = max(0, distanceFromTop)
    if activeDriver == id, gestureCanCollapse == nil {
      gestureCanCollapse = RootTabScrollCollapse.canCollapse(maxDistance: maxDistance)
    }
    if RootTabScrollCollapse.shouldRestore(distanceFromTop: distance, maxDistance: maxDistance,
                                           canCollapse: gestureCanCollapse) {
      lastDistance = distance
      restoreToExpanded()
      return
    }
    guard activeDriver == id else { return }
    guard let previous = lastDistance else {
      lastDistance = distance
      return
    }
    let delta = distance - previous
    guard abs(delta) > 0.01 else { return }
    lastDistance = distance
    // A finger reversing direction during the top restore owns the value again.
    stopDisplayLink()
    if let next = RootTabScrollCollapse.progress(
      current: collapseProgress,
      delta: delta,
      distanceFromTop: distance,
      previousDistance: previous,
      maxDistance: maxDistance,
      canCollapse: gestureCanCollapse
    ) {
      collapseProgress = next
    }
  }

  func reset() {
    stopDisplayLink()
    collapseProgress = 0
    isCollapsed = false
    activeDriver = nil
    lastDriver = nil
    gestureCanCollapse = nil
    lastDistance = nil
  }

  /// Reads the displayed value for the small bottom chrome views. Reduce Motion
  /// uses the settled state instead of following the scroll position.
  func displayProgress(reduceMotion: Bool) -> CGFloat {
    reduceMotion ? (isCollapsed ? 1 : 0) : collapseProgress
  }

  /// Restores the full footer from the top or a shortened list without
  /// snapping the composer upward in a single frame.
  private func restoreToExpanded() {
    guard allowsCollapse else {
      reset()
      return
    }
    if collapseProgress == 0 {
      stopDisplayLink()
      if isCollapsed { isCollapsed = false }
      return
    }
    startSettle(to: 0)
  }

  private func settle() {
    guard allowsCollapse else {
      reset()
      return
    }
    startSettle(to: RootTabScrollCollapse.settleTarget(for: collapseProgress))
  }

  private func startSettle(to target: CGFloat) {
    if collapseProgress == target {
      stopDisplayLink()
      collapseProgress = target
      isCollapsed = target == 1
      return
    }
    if displayLink != nil, settleTo == target { return }
    settleFrom = collapseProgress
    settleTo = target
    settleStart = CACurrentMediaTime()
    startDisplayLink()
  }

  private func startDisplayLink() {
    stopDisplayLink()
    let proxy = DisplayLinkProxy(owner: self)
    let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
    link.add(to: .main, forMode: .common)
    displayLinkProxy = proxy
    displayLink = link
  }

  private func stopDisplayLink() {
    displayLink?.invalidate()
    displayLink = nil
    displayLinkProxy = nil
  }

  fileprivate func stepDisplayLink(_ link: CADisplayLink) {
    let elapsed = max(0, link.timestamp - settleStart)
    let fraction = min(max(elapsed / RootTabScrollCollapse.settleDuration, 0), 1)
    let eased = 1 - pow(1 - fraction, 3)
    collapseProgress = settleFrom + (settleTo - settleFrom) * eased
    guard fraction >= 1 else { return }
    collapseProgress = settleTo
    isCollapsed = settleTo == 1
    stopDisplayLink()
  }
}

private final class DisplayLinkProxy: NSObject {
  weak var owner: RootTabScrollState?

  init(owner: RootTabScrollState) {
    self.owner = owner
  }

  @objc func tick(_ link: CADisplayLink) {
    guard let owner else {
      link.invalidate()
      return
    }
    MainActor.assumeIsolated {
      owner.stepDisplayLink(link)
    }
  }
}
