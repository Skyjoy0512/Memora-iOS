import SwiftUI

/// Plays an approved drawing exactly as exported. It repeats while work is
/// running; `isFinished` plays the closing part once and rests on its last
/// frame. Never set `isFinished` before the result is really saved.
struct MemoraFramePlayer: View {
  enum Drawing: String {
    /// 文字起こし中：ふたりの会話
    case transcribing = "motion-transcribing"
    /// 要約中：紙を綴じる
    case summarizing = "motion-summarizing"
  }

  var drawing: Drawing
  var isFinished = false
  var label: LocalizedStringKey

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraInk) private var ink
  @Environment(\.scenePhase) private var scenePhase
  @State private var clip: MemoraFrameClip?
  @State private var start = Date.now

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion || scenePhase != .active)) { context in
      Canvas { canvas, size in
        guard let clip, !clip.frames.isEmpty else { return }
        draw(clip, frame: frameIndex(clip, at: context.date), size: size, in: &canvas)
      }
    }
    .aspectRatio(4 / 3, contentMode: .fit)
    .task(id: drawing.rawValue) {
      clip = MemoraFrameClip.load(drawing.rawValue)
      start = .now
    }
    .onChange(of: isFinished) { start = .now }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
  }

  private func frameIndex(_ clip: MemoraFrameClip, at date: Date) -> Int {
    let last = clip.frames.count - 1
    let closing = clip.finish.flatMap { $0.count == 2 ? $0 : nil }
    if reduceMotion { return min(last, closing?[1] ?? last / 5) }
    let elapsed = max(0, Int(date.timeIntervalSince(start) * clip.fps))
    if isFinished, let closing { return min(last, min(closing[1], closing[0] + elapsed)) }
    return elapsed % clip.frames.count
  }

  private func draw(_ clip: MemoraFrameClip, frame: Int, size: CGSize, in canvas: inout GraphicsContext) {
    let scale = min(size.width / clip.width, size.height / clip.height)
    for layer in clip.frames[frame] where layer.count == 5 {
      let index = Int(layer[0])
      guard clip.paths.indices.contains(index) else { continue }
      let path = Path(MemoraHandPath.cgPath(clip.paths[index], scale: scale / clip.unit))
      if let fill = color(layer[1]) { canvas.fill(path, with: .color(fill.opacity(layer[4]))) }
      if let stroke = color(layer[2]) {
        canvas.stroke(path, with: .color(stroke.opacity(layer[4])),
                      style: StrokeStyle(lineWidth: CGFloat(layer[3]) * scale, lineCap: .round, lineJoin: .round))
      }
    }
  }

  private func color(_ role: Double) -> Color? {
    switch Int(role) {
    case 1: ink?.text ?? MemoraPalette.textPrimary
    case 2: ink.flatMap { $0.hasLightText ? $0.surface : nil } ?? MemoraPalette.card
    default: nil
    }
  }
}
