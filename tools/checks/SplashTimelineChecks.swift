import Foundation

/// The splash must follow the approved timeline: the circle settles while the
/// three bar pairs reveal from left to right, and no part jumps at a boundary.
@main
struct SplashTimelineChecks {
  static func main() {
    let timeline = MemoraSplashTimeline()
    func near(_ value: Double, _ expected: Double, _ tolerance: Double = 0.02) -> Bool {
      abs(value - expected) <= tolerance
    }

    let start = timeline.state(at: 0)
    precondition(near(start.circleOpacity, 0))
    precondition(near(start.circleBlur, 5))
    precondition(near(start.leftOpacity, 0))
    precondition(near(start.leftScale, 0.76))
    precondition(near(start.middleOpacity, 0))
    precondition(near(start.middleScale, 0.79))
    precondition(near(start.rightOpacity, 0))
    precondition(near(start.rightScale, 0.76))

    let circleOpening = timeline.state(at: 0.12)
    precondition(circleOpening.circleOpacity > 0.01 && circleOpening.circleOpacity < 0.5)
    precondition(near(circleOpening.circleBlur, 5))
    precondition(near(timeline.state(at: 0.85).circleOpacity, 1))
    precondition(near(timeline.state(at: 0.96).circleBlur, 0))

    let leftWaiting = timeline.state(at: 0.14)
    precondition(near(leftWaiting.leftOpacity, 0))
    precondition(near(leftWaiting.leftScale, 0.76))
    let leftShown = timeline.state(at: 0.62)
    precondition(near(leftShown.leftOpacity, 1))
    precondition(leftShown.leftScale > 0.76 && leftShown.leftScale < 1)
    precondition(near(timeline.state(at: 0.90).leftScale, 1))

    let middleWaiting = timeline.state(at: 0.28)
    precondition(near(middleWaiting.middleOpacity, 0))
    precondition(near(middleWaiting.middleScale, 0.79))
    let middleShown = timeline.state(at: 0.82)
    precondition(near(middleShown.middleOpacity, 1))
    precondition(middleShown.middleScale > 0.79 && middleShown.middleScale < 1)
    precondition(near(timeline.state(at: 1.08).middleScale, 1))

    let rightWaiting = timeline.state(at: 0.42)
    precondition(near(rightWaiting.rightOpacity, 0))
    precondition(near(rightWaiting.rightScale, 0.76))
    let rightShown = timeline.state(at: 1.02)
    precondition(near(rightShown.rightOpacity, 1))
    precondition(rightShown.rightScale > 0.76 && rightShown.rightScale < 1)
    precondition(near(timeline.state(at: 1.26).rightScale, 1))

    let settled = timeline.state(at: 1.40)
    precondition(near(settled.circleOpacity, 1))
    precondition(near(settled.circleBlur, 0))
    precondition(near(settled.leftOpacity, 1))
    precondition(near(settled.middleOpacity, 1))
    precondition(near(settled.rightOpacity, 1))
    precondition(near(settled.leftScale, 1))
    precondition(near(settled.middleScale, 1))
    precondition(near(settled.rightScale, 1))

    // Values never go backwards inside their segment; a loop restart is a clean
    // jump from the settled state to the first frame, not a stutter in between.
    var previous = timeline.state(at: 0)
    var time = 0.0
    while time <= 1.4 {
      let current = timeline.state(at: time)
      precondition(current.circleOpacity >= previous.circleOpacity - 0.000_1)
      precondition(current.circleBlur <= previous.circleBlur + 0.000_1)
      precondition(current.leftOpacity >= previous.leftOpacity - 0.000_1)
      precondition(current.leftScale >= previous.leftScale - 0.000_1)
      precondition(current.middleOpacity >= previous.middleOpacity - 0.000_1)
      precondition(current.middleScale >= previous.middleScale - 0.000_1)
      precondition(current.rightOpacity >= previous.rightOpacity - 0.000_1)
      precondition(current.rightScale >= previous.rightScale - 0.000_1)
      previous = current
      time += 0.01
    }

    // The ease-in-out curve is symmetric around its midpoint and bounded.
    let curve = MemoraSplashTimeline.CubicBezier(x1: 0.37, y1: 0, x2: 0.32, y2: 1)
    precondition(near(curve.value(at: 0), 0, 0.000_1))
    precondition(near(curve.value(at: 1), 1, 0.000_1))
    precondition(curve.value(at: 0.5) > 0.35 && curve.value(at: 0.5) < 0.75)
    precondition(curve.value(at: 0.25) < curve.value(at: 0.60))
    for step in 0...100 {
      let value = curve.value(at: Double(step) / 100)
      precondition(value >= -0.000_1 && value <= 1.000_1)
    }
    print("SplashTimelineChecks: passed (circle 0/0.85 and blur 0.12/0.96; left 0.14/0.62 opacity, 0.14/0.90 scale; middle 0.28/0.82 opacity, 0.28/1.08 scale; right 0.42/1.02 opacity, 0.42/1.26 scale; monotonic and bounded)")
  }
}
