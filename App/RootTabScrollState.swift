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
      activeDriver = id
      lastDistance = nil
    } else if activeDriver == id {
      activeDriver = nil
      lastDistance = nil
      settle()
    }
  }

  func scrollChanged(id: UUID, distanceFromTop: CGFloat, maxDistance: CGFloat) {
    guard allowsCollapse, visibleDrivers.contains(id) else { return }
    let distance = max(0, distanceFromTop)
    if RootTabScrollCollapse.shouldRestore(distanceFromTop: distance, maxDistance: maxDistance) {
      lastDistance = distance
      stopDisplayLink()
      if collapseProgress != 0 { collapseProgress = 0 }
      if isCollapsed { isCollapsed = false }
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
    stopDisplayLink()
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
    guard allowsCollapse else {
      reset()
      return
    }
    let target = RootTabScrollCollapse.settleTarget(for: collapseProgress)
    guard collapseProgress != target else {
      stopDisplayLink()
      collapseProgress = target
      isCollapsed = target == 1
      return
    }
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
