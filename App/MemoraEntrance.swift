import SwiftUI

/// 画面を開いた時の動き。題名、まとまり、行が、上から順に一度だけ現れる。
///
/// 画面のいちばん外に `.memoraScreenEntrance()`、中のまとまりと行に
/// `.memoraEnter()` を付ける。順番は画面の中の高さで決まるので、番号は要らない。
extension View {
  /// Opens one screen. Keep it outside `MemoraList`, `MemoraForm` and scroll views.
  func memoraScreenEntrance() -> some View {
    modifier(MemoraScreenEntrance())
  }

  /// One part or row. Anything that shows up after the screen has opened, such
  /// as rows reached by scrolling, is simply there.
  func memoraEnter() -> some View {
    modifier(MemoraEnter())
  }

  /// A drawing, icon or tile that is written from its left edge as it enters.
  func memoraDrawIn(delay: Double = 0) -> some View {
    modifier(MemoraDrawIn(delay: delay, redraw: 0))
  }

  /// Writes the drawing again each time `value` changes, for example when
  /// another folder mark is chosen.
  func memoraDrawIn<Value: Hashable>(on value: Value) -> some View {
    modifier(MemoraDrawIn(delay: 0, redraw: value.hashValue))
  }

  /// A face tilts its head once as it enters.
  func memoraNod() -> some View {
    modifier(MemoraNod())
  }
}

/// Remembers when a screen opened. Nothing observes it, so it never redraws a view.
@MainActor
final class MemoraEntranceClock {
  static let window = 0.7
  private static let step = 0.042
  private static let rowPitch = 62.0
  private static let lastStep = 13.0

  private var openedAt: ContinuousClock.Instant?

  var isOpening: Bool { elapsed < Self.window }

  private var elapsed: Double {
    guard let openedAt else { return 0 }
    let parts = openedAt.duration(to: .now).components
    return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
  }

  func begin() {
    if openedAt == nil { openedAt = .now }
  }

  /// Lower on the screen means later, and never later than the last step.
  func delay(at y: CGFloat) -> Double {
    begin()
    let place = min(max((Double(y) - 100) / Self.rowPitch, 0), Self.lastStep)
    return max(0, 0.05 + place * Self.step - elapsed)
  }
}

extension EnvironmentValues {
  @Entry var memoraEntranceClock: MemoraEntranceClock?
}

private struct MemoraScreenEntrance: ViewModifier {
  @State private var clock = MemoraEntranceClock()

  func body(content: Content) -> some View {
    content
      // What scrolls under the clock and the round buttons blurs and fades a
      // little more towards the edge. An opaque bar would cut the words off.
      .scrollEdgeEffectStyle(.soft, for: .all)
      .environment(\.memoraEntranceClock, clock)
      // The shared list, form and settings page would fade the same content again.
      .environment(\.memoraIsInsideAppear, true)
      .onAppear { clock.begin() }
  }
}

private struct MemoraEnter: ViewModifier {
  @Environment(\.memoraEntranceClock) private var clock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hasEntered = false

  func body(content: Content) -> some View {
    let isVisible = hasEntered || reduceMotion || clock?.isOpening != true
    content
      .opacity(isVisible ? 1 : 0)
      .offset(y: isVisible ? 0 : 10)
      .onGeometryChange(for: CGFloat.self) { [hasEntered] proxy in
        // A constant after entering, so scrolling does no work here.
        hasEntered ? 0 : proxy.frame(in: .global).minY
      } action: { y in
        guard !hasEntered else { return }
        guard !reduceMotion, let clock, clock.isOpening else { hasEntered = true; return }
        withAnimation(reduceMotion ? nil : MemoraMotion.screenPart.delay(clock.delay(at: y))) { hasEntered = true }
      }
  }
}

private struct MemoraDrawIn: ViewModifier {
  var delay: Double
  var redraw: Int

  @Environment(\.memoraEntranceClock) private var clock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var progress: CGFloat = 0
  @State private var hasEntered = false

  func body(content: Content) -> some View {
    let isDrawn = reduceMotion || (!hasEntered && clock?.isOpening == false)
    content
      .mask(alignment: .leading) {
        Rectangle()
          .padding(-MemoraSpacing.xxs)
          .scaleEffect(x: isDrawn ? 1 : progress, anchor: .leading)
      }
      .onAppear {
        guard !hasEntered else { return }
        hasEntered = true
        guard !reduceMotion, clock?.isOpening != false else { progress = 1; return }
        withAnimation(reduceMotion ? nil : MemoraMotion.drawing.delay(delay)) { progress = 1 }
      }
      .onChange(of: redraw) { _, _ in
        guard !reduceMotion else { return }
        withTransaction(Transaction(animation: nil)) { progress = 0 }
        withAnimation(reduceMotion ? nil : MemoraMotion.drawing) { progress = 1 }
      }
  }
}

private struct MemoraNod: ViewModifier {
  @Environment(\.memoraEntranceClock) private var clock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isUpright = false

  func body(content: Content) -> some View {
    let isStill = isUpright || reduceMotion || clock?.isOpening != true
    content
      .rotationEffect(.degrees(isStill ? 0 : -9), anchor: UnitPoint(x: 0.5, y: 0.9))
      .onAppear {
        guard !isUpright else { return }
        withAnimation(reduceMotion ? nil : MemoraMotion.nod) { isUpright = true }
      }
  }
}

extension MemoraMotion {
  /// A part of a screen arriving: quick at first, then settling.
  static let screenPart = Animation.timingCurve(0.16, 0.84, 0.3, 1, duration: 0.36)
  /// A small drawing written from left to right.
  static let drawing = Animation.timingCurve(0.4, 0.1, 0.4, 1, duration: 0.42)
  static let nod = Animation.spring(duration: 0.5, bounce: 0.4).delay(0.12)
}
