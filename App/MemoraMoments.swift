import SwiftUI

/// The six small motions. Every one happens once, right after the thing it
/// reports, and rests as the same drawing the still icon uses. Reduce Motion
/// goes straight to the finished drawing. None of them delays an action.
enum MemoraMoment {
  static let check = Animation.easeOut(duration: 0.26)
  static let strike = Animation.easeOut(duration: 0.34).delay(0.16)
  static let flag = Animation.easeInOut(duration: 0.5)
  static let flower = Animation.easeInOut(duration: 0.9)
  static let petals = Animation.easeInOut(duration: 0.7).delay(0.9)
  static let steam = Animation.easeOut(duration: 1.2)
}

/// タスクの丸。完了にした時だけチェックを書く。
struct MemoraCheckCircle: View {
  var isOn: Bool
  var size: CGFloat = MemoraIconMetrics.glyph

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Image(icon: .circle, size: size)
      .overlay {
        MemoraInkStroke(gesture: .check, progress: isOn ? 1 : 0)
          .stroke(style: StrokeStyle(lineWidth: size * 2 / 24, lineCap: .round, lineJoin: .round))
          .frame(width: size, height: size)
          .opacity(isOn ? 1 : 0)
          .animation(reduceMotion || !isOn ? nil : MemoraMoment.check, value: isOn)
      }
      .accessibilityHidden(true)
  }
}

/// タスクの題名に引く線。折り返した行も1行ずつ、続けて引く。
struct MemoraStrikeRenderer: TextRenderer {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func draw(layout: Text.Layout, in context: inout GraphicsContext) {
    let total = layout.reduce(CGFloat.zero) { $0 + $1.typographicBounds.width }
    var remaining = total * progress
    for line in layout {
      context.draw(line)
      guard remaining > 0 else { continue }
      let bounds = line.typographicBounds.rect
      let length = min(bounds.width, remaining)
      remaining -= length
      let y = bounds.minY + bounds.height * 0.54
      var path = Path()
      path.move(to: CGPoint(x: bounds.minX, y: y))
      path.addCurve(to: CGPoint(x: bounds.minX + length, y: y - 1),
                    control1: CGPoint(x: bounds.minX + length * 0.33, y: y + 1.4),
                    control2: CGPoint(x: bounds.minX + length * 0.66, y: y - 2))
      context.stroke(path, with: .color(MemoraPalette.textPrimary),
                     style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }
  }
}

extension View {
  /// Replaces `.strikethrough` on a task title.
  func memoraStruck(_ isStruck: Bool) -> some View {
    modifier(MemoraStruck(isStruck: isStruck))
  }
}

private struct MemoraStruck: ViewModifier {
  var isStruck: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content
      .textRenderer(MemoraStrikeRenderer(progress: isStruck ? 1 : 0))
      .animation(reduceMotion || !isStruck ? nil : MemoraMoment.strike, value: isStruck)
  }
}

/// コピー・保存のボタンの中。元のアイコンの場所にチェックを書く。
struct MemoraDoneIcon: View {
  var icon: MemoraIcon
  var isDone: Bool
  var size: CGFloat = 20

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Image(icon: icon, size: size)
      .opacity(isDone ? 0 : 1)
      .overlay {
        MemoraInkStroke(gesture: .tick, progress: isDone ? 1 : 0)
          .stroke(style: StrokeStyle(lineWidth: size * 2 / 24, lineCap: .round, lineJoin: .round))
          .frame(width: size, height: size)
          .animation(reduceMotion || !isDone ? nil : MemoraMoment.check, value: isDone)
      }
      .accessibilityHidden(true)
  }
}

/// 重要マーク。`count` が増えるたびに旗を1回書き直す。
struct MemoraFlagMark: View {
  var count: Int
  var size: CGFloat = 21

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 1

  var body: some View {
    MemoraInkStroke(gesture: .flag, progress: progress)
      .stroke(style: StrokeStyle(lineWidth: size * 2 / 24, lineCap: .round, lineJoin: .round))
      .frame(width: size, height: size)
      .onChange(of: count) { old, new in
        guard new > old, !reduceMotion else { return }
        progress = 0
        withAnimation(MemoraMoment.flag) { progress = 1 }
      }
      .accessibilityHidden(true)
  }
}

/// 一覧の行で処理が終わった時。回る輪から、丸とチェックに替わる。
struct MemoraFinishingSpinner: View {
  var isFinished: Bool
  var size: CGFloat = 16
  var label: LocalizedStringKey = "処理中"

  var body: some View {
    ZStack {
      if isFinished {
        MemoraFinishedCheck(size: size)
      } else {
        MemoraSpinner(size: size, label: label)
      }
    }
    .frame(width: size, height: size)
  }
}

private struct MemoraFinishedCheck: View {
  var size: CGFloat
  @State private var isOn = false

  var body: some View {
    MemoraCheckCircle(isOn: isOn, size: size)
      .onAppear { isOn = true }
  }
}

/// 接続・確認ができた時の花丸。1画面に1つ、出た時に1回だけ書く。
struct MemoraDoneFlower: View {
  var width: CGFloat = 232

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isDrawn = false

  var body: some View {
    let style = StrokeStyle(lineWidth: width * 5 / 240, lineCap: .round, lineJoin: .round)
    ZStack {
      MemoraInkStroke(gesture: .spiral, progress: isDrawn ? 1 : 0)
        .stroke(MemoraPalette.textPrimary, style: style)
        .animation(reduceMotion ? nil : MemoraMoment.flower, value: isDrawn)
      MemoraInkStroke(gesture: .petals, progress: isDrawn ? 1 : 0)
        .stroke(MemoraPalette.textPrimary, style: style)
        .animation(reduceMotion ? nil : MemoraMoment.petals, value: isDrawn)
    }
    .aspectRatio(4 / 3, contentMode: .fit)
    .frame(maxWidth: width)
    .onAppear { isDrawn = true }
    .accessibilityHidden(true)
  }
}

/// 「全部終わりました」のコーヒー。湯気だけを1回書く。
struct MemoraCoffee: View {
  var width: CGFloat = MemoraIllustration.width

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isDrawn = false

  var body: some View {
    Image("Illustrations/tasks-cup")
      .resizable()
      .aspectRatio(4 / 3, contentMode: .fit)
      .overlay {
        MemoraInkStroke(gesture: .steam, progress: isDrawn ? 1 : 0)
          .stroke(MemoraPalette.textPrimary,
                  style: StrokeStyle(lineWidth: width * 4 / 240, lineCap: .round, lineJoin: .round))
          .animation(reduceMotion ? nil : MemoraMoment.steam, value: isDrawn)
      }
      .frame(maxWidth: width)
      .onAppear { isDrawn = true }
      .accessibilityHidden(true)
  }
}
