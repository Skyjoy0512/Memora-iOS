import Foundation
import Observation
import SwiftUI

/// Tracks whether a downward scroll on the active root surface should collapse
/// the primary tab row. The composer and capture button stay mounted.
@MainActor
@Observable
final class RootTabScrollState {
  private(set) var isTabBarHidden = false
  private var activeDriver: UUID?
  private var allowsReveal = false
  private var lastDistance: CGFloat?
  private var downwardTravel: CGFloat = 0
  private var upwardTravel: CGFloat = 0

  private let hideAfter: CGFloat = 20
  private let showAfter: CGFloat = 12
  private let topRevealDistance: CGFloat = 8

  func setDriving(_ id: UUID, _ driving: Bool, allowsReveal: Bool = false) {
    if driving {
      activeDriver = id
      self.allowsReveal = allowsReveal
    } else if activeDriver == id {
      activeDriver = nil
      self.allowsReveal = false
      scrollEnded()
    }
  }

  func scrollChanged(id: UUID, distanceFromTop: CGFloat, maxDistance: CGFloat, canScroll: Bool) {
    guard activeDriver == id else { return }
    guard canScroll else {
      reset()
      return
    }
    let distance = max(0, distanceFromTop)
    guard let previous = lastDistance else {
      lastDistance = distance
      if distance <= topRevealDistance { reveal() }
      return
    }
    guard abs(distance - previous) > 0.01 else { return }
    lastDistance = distance
    if distance <= topRevealDistance {
      reveal()
      return
    }
    let delta = distance - previous
    if delta > 0 {
      downwardTravel += delta
      upwardTravel = 0
    } else {
      // Let a decelerating rubber-band settle without treating the bounce as
      // an upward scroll that would flash the tab row back in.
      guard allowsReveal, distance < maxDistance - 2 else {
        upwardTravel = 0
        return
      }
      upwardTravel -= delta
      downwardTravel = 0
    }
    if !isTabBarHidden, downwardTravel >= hideAfter {
      isTabBarHidden = true
      downwardTravel = 0
    } else if isTabBarHidden, upwardTravel >= showAfter {
      isTabBarHidden = false
      upwardTravel = 0
    }
  }

  func reset() {
    isTabBarHidden = false
    activeDriver = nil
    allowsReveal = false
    lastDistance = nil
    downwardTravel = 0
    upwardTravel = 0
  }

  private func scrollEnded() {
    lastDistance = nil
    downwardTravel = 0
    upwardTravel = 0
  }

  private func reveal() {
    isTabBarHidden = false
    downwardTravel = 0
    upwardTravel = 0
  }
}
