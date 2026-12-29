import SwiftUI

/// One day as one line of the pen: it lies quiet, and it loops where people
/// talked, like the Memora mark. The journal draws it down the page; the
/// review, the week and Home lay it on its side.
struct MemoraDayLine: View {
  struct Segment: Equatable, Sendable {
    enum Kind: Sendable {
      /// A conversation. The line loops.
      case talk
      /// Nothing recorded.
      case quiet
      /// On the way somewhere: a dashed wave.
      case move
      /// Still to come today: dots.
      case next
    }

    var kind: Kind
    var length: CGFloat
    /// Height of a loop. 10-12 on the day page, 8-10 on Home, 4-5 in the week strip.
    var loop: CGFloat = 0
    /// The folder of the conversation. The line itself stays gray; only the
    /// loops take the folder's colour.
    var tone: MemoraTone? = nil
  }

  var segments: [Segment]
  var axis: Axis = .vertical
  var lineWidth: CGFloat = 2.5
  /// Writes the line once, from morning to evening, when the screen opens.
  var isWritten = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  private var length: CGFloat { segments.reduce(0) { $0 + $1.length } }
  private var depth: CGFloat { (segments.map(\.loop).max() ?? 0) * 2.4 + lineWidth * 2 }

  var body: some View {
    DayLineInk(segments: segments, axis: axis, lineWidth: lineWidth,
               progress: reduceMotion || !isWritten ? 1 : progress)
      .frame(width: axis == .vertical ? depth : length, height: axis == .vertical ? length : depth)
      .onAppear {
        guard progress == 0 else { return }
        withAnimation(reduceMotion || !isWritten ? nil : .linear(duration: 2.4)) { progress = 1 }
      }
      .accessibilityHidden(true)
  }
}

private struct DayLineInk: View, Animatable {
  var segments: [MemoraDayLine.Segment]
  var axis: Axis
  var lineWidth: CGFloat
  var progress: Double
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.memoraPageScheme) private var pageScheme
  @Environment(\.memoraInk) private var ink

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  var body: some View {
    let strokes = Self.strokes(for: segments)
    let isDark = (pageScheme ?? colorScheme) == .dark
    let quiet = ink?.sub ?? MemoraPalette.textSecondary
    Canvas { context, size in
      // Loops take longer to write than a straight stretch.
      let total = strokes.reduce(0) { $0 + $1.effort }
      var written = 0.0
      for stroke in strokes {
        let share = total > 0 ? stroke.effort / total : 0
        let part = share > 0 ? min(1, max(0, (progress - written) / share)) : 1
        written += share
        guard part > 0 else { continue }
        var path = Path()
        for (index, point) in stroke.points.enumerated() {
          let place = axis == .vertical
            ? CGPoint(x: lineWidth + point.y, y: point.x)
            : CGPoint(x: point.x, y: size.height - lineWidth - point.y)
          if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
        }
        let isDashed = stroke.kind == .move || stroke.kind == .next
        let dash: [CGFloat] = stroke.kind == .move ? [5, 6] : stroke.kind == .next ? [1, 7] : []
        context.stroke(isDashed ? path : path.trimmedPath(from: 0, to: part),
                       with: .color(stroke.kind == .talk
                                      ? stroke.tone?.ink(isDark: isDark).mark ?? MemoraPalette.textPrimary
                                      : quiet.opacity(isDashed ? 0.6 * part : 0.45)),
                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round, dash: dash))
      }
    }
  }

  private struct Stroke {
    var kind: MemoraDayLine.Segment.Kind
    var points: [CGPoint]
    var effort: Double
    var tone: MemoraTone?
  }

  /// `x` runs along the day and `y` away from it. The same curve as the
  /// approved drawing: loops lean forward and get a little smaller.
  private static func strokes(for segments: [MemoraDayLine.Segment]) -> [Stroke] {
    var start = 0.0
    return segments.map { segment in
      let length = Double(segment.length), loop = Double(segment.loop)
      var points: [CGPoint] = []
      if segment.kind == .talk, loop > 0 {
        let count = max(1, (length / (loop * 1.5)).rounded())
        let advance = length / count / (2 * .pi)
        let samples = Int(count) * 44
        for index in 0...samples {
          let u = Double(index) / Double(samples)
          let t = u * count * 2 * .pi
          let edge = min(1, min(u, 1 - u) * count * 1.5 + 0.05)
          let height = loop * (1.12 - 0.34 * u) * edge * (1 + 0.07 * sin(t * 0.4 + count))
          let along = start + advance * t - advance * (edge > 0.6 ? 1.95 : 0.4 + 2.6 * edge * 0.99) * sin(t)
          let away = height * (1 - cos(t))
          points.append(CGPoint(x: along + 0.31 * away, y: away))
        }
      } else {
        let samples = max(8, Int(length / 3))
        for index in 0...samples {
          let u = Double(index) / Double(samples)
          let edge = min(1, min(u, 1 - u) * 6)
          let away = segment.kind == .quiet ? sin(u * 5.1 + start) : 3.2 * sin(u * length / 7)
          points.append(CGPoint(x: start + u * length, y: edge * away))
        }
      }
      start += length
      return Stroke(kind: segment.kind, points: points, effort: length * (segment.kind == .talk ? 2.2 : 1),
                    tone: segment.tone)
    }
  }
}
