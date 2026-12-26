import SwiftUI

/// Waiting that shows the real progress, and a quote that shows where it came
/// from. Every drawing follows a value the work itself reports; none of them
/// makes the work wait.

// MARK: - 引用

extension View {
  /// 引用から開いた発言。文の後ろに、1行ずつマーカーを引く。
  func memoraMarked(_ isOn: Bool) -> some View { modifier(MemoraMarked(isOn: isOn)) }
}

struct MemoraMarkerRenderer: TextRenderer {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  var displayPadding: EdgeInsets {
    EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
  }

  func draw(layout: Text.Layout, in context: inout GraphicsContext) {
    let total = layout.reduce(CGFloat.zero) { $0 + $1.typographicBounds.width }
    var remaining = total * progress
    for line in layout {
      let bounds = line.typographicBounds.rect
      let length = min(bounds.width, remaining)
      remaining -= length
      if length > 0 {
        let y = bounds.midY
        var path = Path()
        path.move(to: CGPoint(x: bounds.minX + 4, y: y + 0.6))
        path.addCurve(to: CGPoint(x: bounds.minX + max(5, length - 2), y: y - 0.6),
                      control1: CGPoint(x: bounds.minX + length * 0.33, y: y + 1.6),
                      control2: CGPoint(x: bounds.minX + length * 0.66, y: y - 1.6))
        context.stroke(path, with: .color(MemoraPalette.selection),
                       style: StrokeStyle(lineWidth: bounds.height + 2, lineCap: .round))
      }
    }
    for line in layout { context.draw(line) }
  }
}

private struct MemoraMarked: ViewModifier {
  var isOn: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  func body(content: Content) -> some View {
    content
      .textRenderer(MemoraMarkerRenderer(progress: isOn ? (reduceMotion ? 1 : progress) : 0))
      .onChange(of: isOn, initial: true) { _, isOn in
        guard isOn else { progress = 0; return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.8).delay(0.45)) { progress = 1 }
      }
  }
}

// MARK: - 話者を分ける

/// 話者を解析している間だけ。混ざった声が2本に分かれて、また寄る。
struct MemoraVoicesApart: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)) { context in
      let time = reduceMotion ? 2 : context.date.timeIntervalSinceReferenceDate
      Canvas { canvas, size in
        let phase = time.truncatingRemainder(dividingBy: 4)
        let apart = Self.ease((phase - 0.5) / 1) * (1 - Self.ease((phase - 3) / 0.8))
        canvas.stroke(Self.voice(0, time: time, apart: apart, size: size), with: .color(MemoraPalette.textPrimary),
                      style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        canvas.stroke(Self.voice(1, time: time, apart: apart, size: size), with: .color(MemoraPalette.textPrimary),
                      style: StrokeStyle(lineWidth: 4 - 1.4 * apart, lineCap: .round, lineJoin: .round))
      }
    }
    .frame(maxWidth: 280)
    .frame(height: 108)
    .accessibilityHidden(true)
  }

  private static func ease(_ value: Double) -> Double {
    let x = min(1, max(0, value))
    return x * x * (3 - 2 * x)
  }

  private static func voice(_ index: Int, time: Double, apart: Double, size: CGSize) -> Path {
    let speed = index == 0 ? 1.0 : 1.35, reach = index == 0 ? 13.0 : 8.5, loops = index == 0 ? 11.0 : 17.0
    let side = index == 0 ? -1.0 : 1.0
    let scale = size.width / 280
    var path = Path()
    for step in 0...260 {
      let u = Double(step) / 260
      let angle = 2 * Double.pi * (u * loops - time * 0.55 * speed)
      let edge = pow(max(0.001, sin(.pi * u)), 0.7)
      let loud = edge * (0.55 + 0.45 * sin(u * 7.3 + Double(index) * 2.4 + time * 0.8))
      let x = 16 + 248 * u + reach * loud * sin(angle)
      let y = 54 + side * 32 * apart + sin(u * 5 + Double(index) * 2) * 1.5 - reach * 1.15 * loud * cos(angle)
      let point = CGPoint(x: x * scale, y: size.height / 2 + (y - 54) * scale)
      if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
  }
}

// MARK: - 取り込み

/// 進んだ分だけ紙ひこうきが飛ぶ。`value` は本当の進み具合。
struct MemoraPlaneProgress: View {
  /// 0...1
  var value: Double
  var label: LocalizedStringKey = "取り込みの進み具合"

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let fraction = min(1, max(0, value.isFinite ? value : 0))
    MemoraPlaneDrawing(progress: 0.03 + 0.97 * fraction)
      .aspectRatio(320 / 132, contentMode: .fit)
      .frame(maxWidth: 264)
      .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: fraction)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(label)
      .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
  }
}

private struct MemoraPlaneDrawing: View, Animatable {
  var progress: Double

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  private static let route: [CGPoint] = (0...160).map { step in
    let u = Double(step) / 160
    let near = exp(-pow((u - 0.44) / 0.11, 2))
    let angle = (u - 0.44) / 0.2 * .pi
    return CGPoint(x: 34 + 236 * u + 30 * near * sin(-angle * 1.6),
                   y: 106 - 58 * u * u - 12 * sin(u * 6) - 46 * near * (1 + cos(angle)) / 2)
  }

  var body: some View {
    Canvas { context, size in
      let scale = size.width / 320
      context.scaleBy(x: scale, y: scale)
      let route = Self.route, last = route.count - 1
      let index = min(last - 1, max(0, Int(progress * Double(last))))
      context.stroke(Self.line(route), with: .color(MemoraPalette.border), style: Self.style(3.4))
      context.stroke(Self.line(Array(route[...index])), with: .color(MemoraPalette.textPrimary), style: Self.style(4))

      let before = route[max(0, index - 3)], after = route[min(last, index + 3)]
      context.translateBy(x: route[index].x, y: route[index].y)
      context.rotate(by: .radians(atan2(after.y - before.y, after.x - before.x) * 0.8))
      context.scaleBy(x: 0.74, y: 0.74)
      let wings = Self.shape([(44, -6), (-34, -26), (-16, -2), (-22, 22)])
      context.fill(wings, with: .color(MemoraPalette.card))
      context.stroke(wings, with: .color(MemoraPalette.textPrimary), style: Self.style(5.4))
      let fold = Self.shape([(44, -6), (-16, -2), (-10, 16), (2, 6)])
      context.fill(fold, with: .color(MemoraPalette.textPrimary))
      context.stroke(fold, with: .color(MemoraPalette.textPrimary), style: Self.style(3.5))
    }
  }

  private static func style(_ width: CGFloat) -> StrokeStyle {
    StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
  }

  private static func line(_ points: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(points)
    return path
  }

  private static func shape(_ points: [(CGFloat, CGFloat)]) -> Path {
    var path = line(points.map { CGPoint(x: $0.0, y: $0.1) })
    path.closeSubpath()
    return path
  }
}

// MARK: - PDF

/// できたページが上から1枚ずつ重なる。5枚を超える時は、進んだ割合で5枚まで。
struct MemoraPageStack: View {
  var completed: Int
  var total: Int

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let limit = 5

  private var sheets: Int {
    guard total > 0, completed > 0 else { return 0 }
    guard total > Self.limit else { return min(completed, total) }
    return min(Self.limit, Int((Double(completed) / Double(total) * Double(Self.limit)).rounded(.up)))
  }

  var body: some View {
    ZStack {
      ForEach(0..<sheets, id: \.self) { index in
        MemoraPageSheet()
          .rotationEffect(.degrees(Double((index * 37) % 5 - 2) * 0.35))
          .offset(x: CGFloat(index) * 5 - 10, y: 10 - CGFloat(index) * 5)
          .transition(.offset(y: -44).combined(with: .opacity))
      }
    }
    .frame(maxWidth: .infinity)
    .frame(height: 156)
    .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: sheets)
    .accessibilityHidden(true)
  }
}

private struct MemoraPageSheet: View {
  var body: some View {
    Canvas { context, size in
      let page = Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3), cornerRadius: MemoraRadius.small)
      context.fill(page, with: .color(MemoraPalette.card))
      context.stroke(page, with: .color(MemoraPalette.textPrimary), style: StrokeStyle(lineWidth: 3.4, lineJoin: .round))
      Self.write(in: &context, y: 24, to: 56, width: 3.6, color: MemoraPalette.textPrimary)
      for (index, y) in [44.0, 60, 76, 92].enumerated() {
        Self.write(in: &context, y: y, to: index == 3 ? 48 : 78, width: 2.8, color: MemoraPalette.textSecondary.opacity(0.6))
      }
    }
    .frame(width: 96, height: 126)
  }

  private static func write(in context: inout GraphicsContext, y: CGFloat, to end: CGFloat, width: CGFloat, color: Color) {
    var path = Path()
    path.move(to: CGPoint(x: 18, y: y))
    path.addQuadCurve(to: CGPoint(x: end, y: y - 0.6), control: CGPoint(x: (18 + end) / 2, y: y + 0.9))
    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
  }
}

// MARK: - モデルの取得

/// 進んだ分だけ、線が瓶にたまる。終わるとふたが閉まる。
struct MemoraJarProgress: View {
  /// 0...1
  var value: Double
  var label: LocalizedStringKey = "取得の進み具合"

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let style = StrokeStyle(lineWidth: 3.8, lineCap: .round, lineJoin: .round)

  var body: some View {
    let fraction = min(1, max(0, value.isFinite ? value : 0))
    let isFull = fraction >= 1
    ZStack {
      MemoraJarShape(part: .glass).fill(MemoraPalette.card)
      MemoraJarShape(part: .glass).stroke(MemoraPalette.textPrimary, style: Self.style)
      MemoraJarShape(part: .line, progress: fraction)
        .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2.9, lineCap: .round, lineJoin: .round))
        .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: fraction)
      ZStack {
        MemoraJarShape(part: .lid).fill(MemoraPalette.textPrimary)
        MemoraJarShape(part: .lid).stroke(MemoraPalette.textPrimary, style: Self.style)
      }
      .offset(y: isFull ? 0 : -18)
      .opacity(isFull ? 1 : 0)
      .animation(reduceMotion ? nil : .bouncy(duration: 0.35, extraBounce: 0.05).delay(0.3), value: isFull)
    }
    .frame(width: 112, height: 136)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
  }
}

private struct MemoraJarShape: Shape {
  enum Part { case glass, lid, line }

  var part: Part
  var progress: Double = 1

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    let size = MemoraJarPaths.size
    let scale = min(rect.width / size.width, rect.height / size.height)
    let numbers = switch part {
    case .glass: MemoraJarPaths.glass
    case .lid: MemoraJarPaths.lid
    case .line: MemoraJarPaths.line
    }
    let path = Path(MemoraHandPath.cgPath(numbers, scale: scale / MemoraJarPaths.unit))
      .offsetBy(dx: rect.midX - size.width * scale / 2, dy: rect.midY - size.height * scale / 2)
    return part == .line ? path.trimmedPath(from: 0, to: min(1, progress)) : path
  }
}
