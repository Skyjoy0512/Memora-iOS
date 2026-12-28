import SwiftUI

/// The only spinner in the app: one pen ring. Use it for waits without a known
/// length, inside buttons and beside a short label.
struct MemoraSpinner: View {
  var size: CGFloat = 20
  var color: Color = MemoraPalette.textPrimary
  var label: LocalizedStringKey = "読み込み中"
  /// Known-long work (processing rows, imports, exports) shows the ring at
  /// once and keeps it through scrolling instead of restarting a delay per cell.
  var immediate = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var isVisible = false

  private static let turn: Double = 1.1

  var body: some View {
    Group {
      if immediate || isVisible {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion || scenePhase != .active)) { context in
          let turns = context.date.timeIntervalSinceReferenceDate / Self.turn
          Path(MemoraHandPath.cgPath(MemoraMarkPath.ring, scale: size / MemoraHandPath.grid))
            .fill(color, style: FillStyle(eoFill: true))
            .rotationEffect(.degrees(reduceMotion ? 0 : turns.truncatingRemainder(dividingBy: 1) * 360))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.updatesFrequently)
      } else {
        Color.clear
          .accessibilityHidden(true)
      }
    }
    .frame(width: size, height: size)
    .task(id: immediate) {
      guard !immediate else {
        isVisible = true
        return
      }
      isVisible = false
      try? await Task.sleep(for: MemoraLoadingPolicy.spinnerDelay)
      guard !Task.isCancelled else { return }
      isVisible = true
    }
  }
}
