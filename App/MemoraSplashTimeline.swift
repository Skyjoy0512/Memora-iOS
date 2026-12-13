import Foundation

/// The approved 2-second splash timeline. The app plays it once and does not
/// hold the first screen for the whole loop; this value type exists so the
/// curves can be checked without a running view.
struct MemoraSplashTimeline: Sendable {
  struct Segment: Sendable {
    var start: TimeInterval
    var end: TimeInterval
    var curve: CubicBezier

    func value(at time: TimeInterval) -> Double {
      guard end > start else { return time >= end ? 1 : 0 }
      let progress = min(1, max(0, (time - start) / (end - start)))
      return curve.value(at: progress)
    }
  }

  struct CubicBezier: Sendable {
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double

    func value(at x: Double) -> Double {
      let target = min(1, max(0, x))
      if target == 0 || target == 1 { return target }
      var lower = 0.0
      var upper = 1.0
      var parameter = target
      for _ in 0..<12 {
        let currentX = sampleX(parameter)
        if abs(currentX - target) < 0.000_01 { break }
        if currentX < target { lower = parameter } else { upper = parameter }
        parameter = (lower + upper) / 2
      }
      return sampleY(parameter)
    }

    private func sampleX(_ t: Double) -> Double {
      let inverse = 1 - t
      return 3 * inverse * inverse * t * x1 + 3 * inverse * t * t * x2 + t * t * t
    }

    private func sampleY(_ t: Double) -> Double {
      let inverse = 1 - t
      return 3 * inverse * inverse * t * y1 + 3 * inverse * t * t * y2 + t * t * t
    }
  }

  struct State: Equatable, Sendable {
    var circleOpacity: Double
    var circleBlur: Double
    var upperOpacity: Double
    var upperScale: Double
    var lowerOpacity: Double
    var lowerScale: Double
  }

  static let period: TimeInterval = 2.0
  static let circleOpacity = Segment(start: 0, end: 0.85,
    curve: CubicBezier(x1: 0.37, y1: 0, x2: 0.32, y2: 1))
  static let circleBlur = Segment(start: 0.12, end: 0.96,
    curve: CubicBezier(x1: 0.26, y1: 0, x2: 0.24, y2: 1))
  static let upperOpacity = Segment(start: 0.25, end: 0.90,
    curve: CubicBezier(x1: 0.37, y1: 0, x2: 0.32, y2: 1))
  static let upperScale = Segment(start: 0.25, end: 1.22,
    curve: CubicBezier(x1: 0.22, y1: 0.62, x2: 0.29, y2: 1))
  static let lowerOpacity = Segment(start: 0.41, end: 1.07,
    curve: CubicBezier(x1: 0.37, y1: 0, x2: 0.32, y2: 1))
  static let lowerScale = Segment(start: 0.41, end: 1.40,
    curve: CubicBezier(x1: 0.22, y1: 0.62, x2: 0.29, y2: 1))

  func state(at time: TimeInterval) -> State {
    let blur = time <= 0.12 ? 5 : 5 * (1 - Self.circleBlur.value(at: time))
    return State(
      circleOpacity: Self.circleOpacity.value(at: time),
      circleBlur: max(0, blur),
      upperOpacity: Self.upperOpacity.value(at: time),
      upperScale: 0.76 + 0.24 * Self.upperScale.value(at: time),
      lowerOpacity: Self.lowerOpacity.value(at: time),
      lowerScale: 0.79 + 0.21 * Self.lowerScale.value(at: time))
  }
}
