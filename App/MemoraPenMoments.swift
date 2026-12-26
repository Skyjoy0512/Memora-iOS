import SwiftUI

/// Pen gestures tied to something that really happened. Each plays once, never
/// delays the work, and is skipped by Reduce Motion.

// MARK: - 録音

extension View {
  /// 録音の始まり。線が左から伸びて、そのまま声の線になる。
  func memoraLineIn() -> some View { modifier(MemoraLineIn()) }

  /// 録音を保存した直後の記録の題名。下に一本引いて、消える。
  func memoraSavedLine(_ isJustSaved: Bool, onFinish: @escaping () -> Void = {}) -> some View {
    modifier(MemoraSavedLine(isJustSaved: isJustSaved, onFinish: onFinish))
  }

  /// 紙のカレンダーに丸を付けるように、日付を囲む。
  func memoraCircled(_ isOn: Bool) -> some View { modifier(MemoraCircled(isOn: isOn)) }
}

private struct MemoraLineIn: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isShown = false

  func body(content: Content) -> some View {
    content
      .mask(alignment: .leading) {
        Rectangle()
          .scaleEffect(x: isShown || reduceMotion ? 1 : 0.001, anchor: .leading)
          .padding(.vertical, -MemoraSpacing.xxl)
      }
      .onAppear {
        guard !reduceMotion else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.75).delay(0.15)) { isShown = true }
      }
  }
}

/// 完了を押してから保存が終わるまで。声の線がロゴに丸まる。
/// Show it only while `isSavingCapture` is true, in place of the voice line.
struct MemoraGatheringLine: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  var body: some View {
    MemoraGatheringShape(progress: reduceMotion ? 1 : progress)
      .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
      .aspectRatio(4, contentMode: .fit)
      .onAppear {
        guard !reduceMotion else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.55)) { progress = 1 }
      }
      .accessibilityHidden(true)
  }
}

struct MemoraGatheringShape: Shape {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let voice = MemoraGatheringPoints.voice, mark = MemoraGatheringPoints.mark
    let scale = rect.width / 320
    let count = min(voice.count, mark.count) / 2
    var path = Path()
    for index in 0..<count {
      let x = Double(voice[index * 2]) + Double(mark[index * 2] - voice[index * 2]) * progress
      let y = Double(voice[index * 2 + 1]) + Double(mark[index * 2 + 1] - voice[index * 2 + 1]) * progress
      let point = CGPoint(x: rect.minX + x / 10 * scale, y: rect.midY + (y / 10 - 40) * scale)
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
  }
}

private struct MemoraSavedLine: ViewModifier {
  var isJustSaved: Bool
  var onFinish: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0
  @State private var opacity: Double = 1

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .bottomLeading) {
        MemoraSavedStroke(progress: progress)
          .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
          .frame(height: 6)
          .offset(y: MemoraSpacing.xs)
          .opacity(opacity)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .task(id: isJustSaved) {
        guard isJustSaved else { return }
        guard !reduceMotion else { return onFinish() }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.25)) { progress = 1 }
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5)) { opacity = 0 }
        onFinish()
      }
  }
}

private struct MemoraSavedStroke: Shape {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    var path = Path()
    path.move(to: CGPoint(x: rect.minX, y: rect.midY + 1))
    path.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY - 1),
                  control1: CGPoint(x: rect.minX + rect.width * 0.32, y: rect.midY + 2.4),
                  control2: CGPoint(x: rect.minX + rect.width * 0.66, y: rect.midY - 2.4))
    return path.trimmedPath(from: 0, to: min(1, progress))
  }
}

// MARK: - 次の会議

private struct MemoraCircled: ViewModifier {
  var isOn: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  func body(content: Content) -> some View {
    content
      .overlay {
        MemoraHandCircle(progress: isOn ? (reduceMotion ? 1 : progress) : 0)
          .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
          .padding(-MemoraSpacing.xs)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .onChange(of: isOn, initial: true) { _, isOn in
        guard isOn else { progress = 0; return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.65)) { progress = 1 }
      }
  }
}

private struct MemoraHandCircle: Shape {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    var path = Path()
    for step in 0...96 {
      let u = Double(step) / 96
      let angle = -2.5 + u * 2 * .pi * 1.12
      let point = CGPoint(x: rect.midX + rect.width / 2 * (0.95 + 0.07 * u) * cos(angle),
                          y: rect.midY + rect.height / 2 * (0.9 + 0.14 * u) * sin(angle) - 1.5 * u)
      if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path.trimmedPath(from: 0, to: min(1, progress))
  }
}

// MARK: - Ask AI

/// 引っぱった分だけロゴが書かれる。指に付いて動くので、時間では動かさない。
struct MemoraPullMark: View {
  /// 0...1. Pass the real pull divided by the distance that starts the action.
  var progress: Double
  var width: CGFloat = 44

  var body: some View {
    MemoraMarkLine(progress: min(1, max(0, progress)))
      .stroke(MemoraPalette.textPrimary, style: MemoraMarkLine.style(width: width))
      .frame(width: width, height: width * MemoraMarkPath.lineSize.height / MemoraMarkPath.lineSize.width)
      .accessibilityHidden(true)
  }
}

/// 回答の最後のロゴ。見ている間に回答が終わった時だけ、一度書く。
struct MemoraClosingMark: View {
  var writes: Bool
  var width: CGFloat = MemoraBrandTokens.inlineSymbolWidth

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: Double = 0

  var body: some View {
    if writes && !reduceMotion {
      MemoraPullMark(progress: 1, width: width)
        .hidden()
        .overlay {
          MemoraMarkLine(progress: progress)
            .stroke(MemoraPalette.textPrimary, style: MemoraMarkLine.style(width: width))
        }
        .onAppear { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.55)) { progress = 1 } }
        .accessibilityHidden(true)
    } else {
      MemoraSymbol(width: width, variant: .compact)
        .accessibilityHidden(true)
    }
  }
}

private struct MemoraMarkLine: Shape {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  static func style(width: CGFloat) -> StrokeStyle {
    StrokeStyle(lineWidth: MemoraMarkPath.lineWeight * width / MemoraMarkPath.lineSize.width,
                lineCap: .round, lineJoin: .round)
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    return Path(MemoraHandPath.cgPath(MemoraMarkPath.line, scale: rect.width / MemoraMarkPath.lineSize.width))
      .trimmedPath(from: 0, to: min(1, progress))
      .offsetBy(dx: rect.minX, dy: rect.minY)
  }
}

// MARK: - 取り消し

/// 取り消せる残り時間。輪がほどけ終わると、取り消しも消える。
struct MemoraUndoRing: View {
  /// The model's real display time. Never a number of its own.
  var duration: TimeInterval
  var size: CGFloat = 20

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var remaining: Double = 1

  var body: some View {
    if !reduceMotion {
      ZStack {
        Circle().stroke(MemoraPalette.border, lineWidth: 2)
        Circle()
          .trim(from: 0, to: remaining)
          .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
          .rotationEffect(.degrees(-90))
          .scaleEffect(x: -1)
      }
      .frame(width: size, height: size)
      .onAppear { withAnimation(reduceMotion ? nil : .linear(duration: duration)) { remaining = 0 } }
      .accessibilityHidden(true)
    }
  }
}
