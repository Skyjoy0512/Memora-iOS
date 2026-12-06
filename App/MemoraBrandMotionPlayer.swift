#if DEBUG
import SwiftUI

/// A native gallery study of one Motion Atlas scene. It draws the reviewed
/// 96-point contours and tracks in a fixed 400×230 space; production does not
/// run this player. Reduce Motion holds the final frame and the player pauses
/// when the scene is not active.
struct MemoraBrandMotionPlayer: View {
  var scene: BrandMotionScene

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var progress: Double = 0
  @State private var isPlaying = false
  @State private var startedAt = Date.now
  @State private var playID = UUID()

  private var duration: Double { max(0.001, scene.duration / 1000) }

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      TimelineView(.animation(
        minimumInterval: 1 / 60,
        paused: reduceMotion || !isPlaying || scenePhase != .active
      )) { timeline in
        Canvas { context, size in
          let t: Double
          if reduceMotion {
            t = 1
          } else if isPlaying {
            t = min(1, timeline.date.timeIntervalSince(startedAt) / duration)
          } else {
            t = progress
          }
          draw(t: t, in: &context, size: size)
        }
      }
      .aspectRatio(400 / 230, contentMode: .fit)
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(MemoraPalette.border, lineWidth: 0.5)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(scene.title)、\(scene.japan)、\(Int(scene.duration))ミリ秒。\(scene.detail)")

      HStack(spacing: MemoraSpacing.md) {
        Button(isPlaying ? "停止" : "再生",
          icon: isPlaying ? .pauseFill : .playFill) {
          if isPlaying {
            playID = UUID()
            isPlaying = false
            progress = 0
          } else {
            playID = UUID()
            let id = playID
            progress = 0
            startedAt = .now
            isPlaying = true
            Task { @MainActor in
              try? await Task.sleep(for: .seconds(duration))
              guard playID == id else { return }
              isPlaying = false
              progress = 1
            }
          }
        }
        .buttonStyle(.bordered)
        .disabled(reduceMotion)

        Slider(value: $progress, in: 0...1, onEditingChanged: { editing in
          if editing {
            playID = UUID()
            isPlaying = false
          }
        })
        .disabled(reduceMotion)
        .accessibilityLabel("再生位置")

        Text("\(Int(scene.duration))ms")
          .font(.caption.monospacedDigit())
          .foregroundStyle(.secondary)
      }

      Text(reduceMotion
        ? "Reduce Motion: 終了フレームを表示しています。"
        : scene.detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .onDisappear {
      playID = UUID()
      isPlaying = false
    }
  }

  private func draw(t: Double, in context: inout GraphicsContext, size: CGSize) {
    let study = CGSize(width: 400, height: 230)
    let scale = min(size.width / study.width, size.height / study.height)
    let offsetX = (size.width - study.width * scale) / 2
    let offsetY = (size.height - study.height * scale) / 2

    context.translateBy(x: offsetX, y: offsetY)
    context.scaleBy(x: scale, y: scale)

    for track in scene.tracks {
      guard let frame = resolvedFrame(track: track, t: t) else { continue }
      let samples = BrandMotionData.samples[track.piece]
      let points: [CGPoint]
      if let shape = frame.shape {
        points = samples.points(for: shape)
      } else {
        let from = samples.points(for: frame.fromShape)
        let to = samples.points(for: frame.toShape)
        points = zip(from, to).map {
          CGPoint(x: $0.x + ($1.x - $0.x) * frame.u,
            y: $0.y + ($1.y - $0.y) * frame.u)
        }
      }
      let path = Self.smoothPath(points)
        .applying(CGAffineTransform(translationX: frame.x, y: frame.y)
          .scaledBy(x: frame.s, y: frame.s))
      context.opacity = Double(frame.a)
      context.fill(path, with: .color(BrandMotionData.colors[track.piece]))
    }
    context.opacity = 1
  }

  private struct Frame {
    var x: CGFloat
    var y: CGFloat
    var s: CGFloat
    var a: CGFloat
    var shape: BrandMotionShape?
    var fromShape: BrandMotionShape
    var toShape: BrandMotionShape
    var u: CGFloat
  }

  private func resolvedFrame(track: BrandMotionTrack, t: Double) -> Frame? {
    var from = track.start
    var to = track.end
    var start = track.delay
    var finish = track.finish

    if !track.keyframes.isEmpty {
      let frames = track.keyframes
      var index = 1
      while index < frames.count, t > frames[index].t { index += 1 }
      index = min(index, frames.count - 1)
      from = frames[index - 1].frame
      to = frames[index].frame
      start = frames[index - 1].t
      finish = frames[index].t
    }

    guard finish > start else { return nil }
    let u = CGFloat(Self.minimumJerk(min(1, max(0, (t - start) / (finish - start)))))
    let shape: BrandMotionShape?
    if u == 0 { shape = from.shape }
    else if u == 1 { shape = to.shape }
    else if from.shape == to.shape { shape = from.shape }
    else { shape = nil }

    let alpha: CGFloat
    if track.piece == 0 || track.piece == 2 {
      alpha = from.a + (to.a - from.a) * min(1, u * 4)
    } else {
      alpha = from.a + (to.a - from.a) * u
    }

    return Frame(
      x: from.x + (to.x - from.x) * u,
      y: from.y + (to.y - from.y) * u,
      s: from.s + (to.s - from.s) * u,
      a: alpha,
      shape: shape,
      fromShape: from.shape,
      toShape: to.shape,
      u: u)
  }

  private static func minimumJerk(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * x * (10 + x * (-15 + 6 * x))
  }

  private static func smoothPath(_ points: [CGPoint]) -> Path {
    guard points.count > 2 else { return Path() }
    var path = Path()
    path.move(to: points[0])
    for index in 0..<points.count {
      let previous = points[(index + points.count - 1) % points.count]
      let current = points[index]
      let next = points[(index + 1) % points.count]
      let after = points[(index + 2) % points.count]
      let control1 = CGPoint(
        x: current.x + (next.x - previous.x) / 6,
        y: current.y + (next.y - previous.y) / 6)
      let control2 = CGPoint(
        x: next.x - (after.x - current.x) / 6,
        y: next.y - (after.y - current.y) / 6)
      path.addCurve(to: next, control1: control1, control2: control2)
    }
    path.closeSubpath()
    return path
  }
}
#endif
