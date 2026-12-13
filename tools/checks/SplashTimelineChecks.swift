import Foundation

/// The splash must follow the approved timeline: the circle settles before the
/// bars finish growing, and no part jumps at a boundary.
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
    precondition(near(start.upperOpacity, 0))
    precondition(near(start.upperScale, 0.76))
    precondition(near(start.lowerOpacity, 0))
    precondition(near(start.lowerScale, 0.79))

    let circleOpening = timeline.state(at: 0.12)
    precondition(circleOpening.circleOpacity > 0.01 && circleOpening.circleOpacity < 0.5)
    precondition(near(circleOpening.circleBlur, 5))
    precondition(near(timeline.state(at: 0.85).circleOpacity, 1))
    precondition(near(timeline.state(at: 0.96).circleBlur, 0))

    let upperWaiting = timeline.state(at: 0.25)
    precondition(near(upperWaiting.upperOpacity, 0))
    precondition(near(upperWaiting.upperScale, 0.76))
    let upperShown = timeline.state(at: 0.90)
    precondition(near(upperShown.upperOpacity, 1))
    precondition(upperShown.upperScale > 0.76 && upperShown.upperScale < 1)
    precondition(near(timeline.state(at: 1.22).upperScale, 1))

    let lowerWaiting = timeline.state(at: 0.41)
    precondition(near(lowerWaiting.lowerOpacity, 0))
    precondition(near(lowerWaiting.lowerScale, 0.79))
    let lowerShown = timeline.state(at: 1.07)
    precondition(near(lowerShown.lowerOpacity, 1))
    precondition(lowerShown.lowerScale > 0.79 && lowerShown.lowerScale < 1)
    precondition(near(timeline.state(at: 1.40).lowerScale, 1))

    let settled = timeline.state(at: 1.40)
    precondition(near(settled.circleOpacity, 1))
    precondition(near(settled.circleBlur, 0))
    precondition(near(settled.upperOpacity, 1))
    precondition(near(settled.lowerOpacity, 1))
    precondition(near(settled.upperScale, 1))
    precondition(near(settled.lowerScale, 1))

    // Values never go backwards inside their segment; a loop restart is a clean
    // jump from the settled state to the first frame, not a stutter in between.
    var previous = timeline.state(at: 0)
    var time = 0.0
    while time <= 1.4 {
      let current = timeline.state(at: time)
      precondition(current.circleOpacity >= previous.circleOpacity - 0.000_1)
      precondition(current.circleBlur <= previous.circleBlur + 0.000_1)
      precondition(current.upperOpacity >= previous.upperOpacity - 0.000_1)
      precondition(current.upperScale >= previous.upperScale - 0.000_1)
      precondition(current.lowerOpacity >= previous.lowerOpacity - 0.000_1)
      precondition(current.lowerScale >= previous.lowerScale - 0.000_1)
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
    print("SplashTimelineChecks: passed (0/0.85 circle, 0.12/0.96 blur, 0.25/0.90 upper opacity, 0.25/1.22 upper scale, 0.41/1.07 lower opacity, 0.41/1.40 lower scale, monotonic and bounded)")
  }
}
