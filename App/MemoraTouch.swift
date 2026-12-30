import SwiftUI

// さわった時の反応。どれも一度だけで、押した操作を待たせない。
// 「視差効果を減らす」では、動かさずに最後の形にする。触覚は今あるものだけを使う。

extension EnvironmentValues {
  /// True while the row that holds a `MemoraDisclosureArrow` is pressed.
  @Entry var memoraRowIsPressed = false
}

/// 行を押す。面に色が付き、右の矢印が少し先に進む。`List` の外にある行に使う。
struct MemoraRowButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .environment(\.memoraRowIsPressed, configuration.isPressed)
      .memoraFormRowSeparator()
      .contentShape(Rectangle())
      .background(configuration.isPressed ? MemoraPalette.selection : .clear)
      .opacity(isEnabled ? 1 : 0.4)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
      .animation(reduceMotion ? nil
        : (configuration.isPressed ? MemoraMotion.press : MemoraMotion.release),
        value: configuration.isPressed)
  }
}

/// 送信ボタンの中。新しい送信/停止の図柄が、前の形からつながって1回だけ替わる。
struct MemoraSendGlyph: View {
  var icon: MemoraIcon
  var size: CGFloat = MemoraIconMetrics.glyph

  @State private var previous: MemoraIcon?
  @State private var trigger = 0

  private var liveName: String? {
    guard let previous, previous != icon else { return nil }
    if previous == .arrowUp, icon == .stopFill { return "swap-send-stop" }
    if previous == .stopFill, icon == .arrowUp { return "swap-stop-send" }
    return nil
  }

  var body: some View {
    MemoraTapDrawing(name: liveName ?? "", size: size, trigger: trigger) {
      Image(icon: icon, size: size)
    }
    .frame(width: MemoraIconMetrics.touchTarget, height: MemoraIconMetrics.touchTarget)
    .clipShape(Circle())
    .onChange(of: icon) { old, _ in
      previous = old
      trigger += 1
    }
  }
}

/// お気に入り。星がくるっと入り、まわりに線が5本はじける。外す時は静かに消える。
/// `content` はいつものフォルダの絵柄。線が消えたら絵柄に戻る。
struct MemoraFavoriteMoment<Content: View>: View {
  var isFavorite: Bool
  var size: CGFloat = 44
  @ViewBuilder var content: Content

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var celebrations = 0

  var body: some View {
    content
      .keyframeAnimator(initialValue: Moment(), trigger: celebrations) { view, moment in
        view
          .opacity(1 - moment.star)
          .overlay {
            ZStack {
              MemoraStarShape()
                .fill(MemoraPalette.textPrimary)
                .frame(width: size * 0.62, height: size * 0.62)
                .scaleEffect(0.4 + 0.6 * moment.scale)
                .rotationEffect(.degrees(-24 * (1 - moment.scale)))
              MemoraStarRays(progress: moment.rays)
                .stroke(MemoraPalette.textPrimary, style: StrokeStyle(lineWidth: size * 0.05, lineCap: .round))
                .frame(width: size * 1.5, height: size * 1.5)
                .opacity(moment.rays > 0 && moment.rays < 1 ? 1 : 0)
            }
            .opacity(moment.star)
            .accessibilityHidden(true)
          }
      } keyframes: { _ in
        KeyframeTrack(\.star) {
          MoveKeyframe(0)
          CubicKeyframe(1, duration: 0.08)
          LinearKeyframe(1, duration: 0.86)
          CubicKeyframe(0, duration: 0.2)
        }
        KeyframeTrack(\.scale) {
          MoveKeyframe(0)
          SpringKeyframe(1, duration: 0.45, spring: .bouncy)
        }
        KeyframeTrack(\.rays) {
          MoveKeyframe(0)
          LinearKeyframe(0, duration: 0.14)
          CubicKeyframe(1, duration: 0.42)
        }
      }
      .onChange(of: isFavorite) { _, isOn in
        if isOn, !reduceMotion { celebrations += 1 }
      }
  }

  private struct Moment {
    var star = 0.0
    var scale = 0.0
    var rays = 0.0
  }
}

/// The outer edge of the approved star icon, filled.
private struct MemoraStarShape: Shape {
  private static let outline: String = {
    let parts = (MemoraHandGlyphs.table["star"] ?? "").split(separator: "M")
    return parts.max { $0.count < $1.count }.map { "M" + $0 } ?? ""
  }()

  func path(in rect: CGRect) -> Path {
    Path(MemoraHandPath.cgPath(Self.outline, scale: rect.width / MemoraHandPath.grid))
      .offsetBy(dx: rect.minX, dy: rect.minY)
  }
}

private struct MemoraStarRays: Shape {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    var path = Path()
    let radius = rect.width / 2
    let start = min(1, progress * 1.8 + 0.6), end = min(1, 0.6 + progress * 0.9)
    guard progress > 0 else { return path }
    for index in 0..<5 {
      let angle = (Double(index) * 72 - 54) * .pi / 180
      let near = radius * CGFloat(min(start, end) - 0.02), far = radius * CGFloat(max(start, end))
      path.move(to: CGPoint(x: rect.midX + cos(angle) * near, y: rect.midY + sin(angle) * near))
      path.addLine(to: CGPoint(x: rect.midX + cos(angle) * far, y: rect.midY + sin(angle) * far))
    }
    return path
  }
}

/// 開く・閉じるの矢印。半回転する。
struct MemoraOpenArrow: View {
  var isOpen: Bool
  var size: CGFloat = MemoraIconMetrics.accessory

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Image(icon: .chevronDown, size: size)
      .rotationEffect(.degrees(isOpen ? 180 : 0))
      .foregroundStyle(MemoraPalette.textSecondary)
      .animation(reduceMotion ? nil : MemoraMotion.control, value: isOpen)
      .accessibilityHidden(true)
  }
}

/// 再生と一時停止。前の形から次の形へ、図柄の線がつながって1回だけ替わる。
struct MemoraPlayPauseIcon: View {
  var isPlaying: Bool
  var size: CGFloat = MemoraIconMetrics.glyph

  @State private var previous: Bool?
  @State private var trigger = 0

  private var liveName: String {
    guard let previous, previous != isPlaying else { return "" }
    return isPlaying ? "swap-play-pause" : "swap-pause-play"
  }

  var body: some View {
    MemoraTapDrawing(name: liveName, size: size, trigger: trigger) {
      Image(icon: isPlaying ? .pauseFill : .playFill, size: size)
    }
    .accessibilityHidden(true)
    .onChange(of: isPlaying) { old, _ in
      previous = old
      trigger += 1
    }
  }
}

extension View {
  /// 入力がたりない。`attempts` が増えるたびに、小さく首を横にふる。
  /// わけの文は、下に別に出す。
  func memoraShake(on attempts: Int) -> some View {
    modifier(MemoraShake(attempts: attempts))
  }

  /// しぼり込みの丸いボタンを選んだ時。少し縮んで戻る。
  func memoraChipPop(isOn: Bool) -> some View {
    modifier(MemoraChipPop(isOn: isOn))
  }

  /// 件数や残り日数。前の数からくるっと変わる。録音の時間には使わない。
  func memoraCount(_ value: Int) -> some View {
    modifier(MemoraCount(value: value))
  }

  /// たった今送った自分の質問。質問欄のほうから上がってくる。履歴を開いた時は `false`。
  func memoraSentBubble(isNew: Bool) -> some View {
    modifier(MemoraSentBubble(isNew: isNew))
  }
}

private struct MemoraShake: ViewModifier {
  var attempts: Int
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    let isStill = reduceMotion
    content.keyframeAnimator(initialValue: CGFloat.zero, trigger: attempts) { view, x in
      view.offset(x: isStill ? 0 : x)
    } keyframes: { _ in
      CubicKeyframe(-7, duration: 0.08)
      CubicKeyframe(6, duration: 0.09)
      CubicKeyframe(-4, duration: 0.09)
      CubicKeyframe(2, duration: 0.09)
      CubicKeyframe(0, duration: 0.09)
    }
  }
}

private struct MemoraChipPop: ViewModifier {
  var isOn: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    let isStill = reduceMotion
    content.keyframeAnimator(initialValue: CGFloat(1), trigger: isOn) { view, scale in
      view.scaleEffect(isStill ? 1 : scale)
    } keyframes: { _ in
      CubicKeyframe(0.94, duration: 0.09)
      SpringKeyframe(1, duration: 0.34, spring: .bouncy)
    }
  }
}

private struct MemoraCount: ViewModifier {
  var value: Int
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content
      .monospacedDigit()
      .contentTransition(reduceMotion ? .identity : .numericText(value: Double(value)))
      .animation(reduceMotion ? nil : MemoraMotion.control, value: value)
  }
}

private struct MemoraSentBubble: ViewModifier {
  var isNew: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hasArrived = false

  func body(content: Content) -> some View {
    let isThere = hasArrived || !isNew || reduceMotion
    content
      .scaleEffect(isThere ? 1 : 0.86, anchor: .bottomTrailing)
      .offset(y: isThere ? 0 : 38)
      .opacity(isThere ? 1 : 0)
      .onAppear {
        guard !hasArrived else { return }
        withAnimation(reduceMotion || !isNew
          ? nil : .timingCurve(0.3, 1.25, 0.45, 1, duration: 0.46)) { hasArrived = true }
      }
  }
}
