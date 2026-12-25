import SwiftUI

/// The Share Extension's small pen ring. It stays still when Reduce Motion is
/// on and when the extension is not active.
struct ShareSpinner: View {
  var size: CGFloat = 18

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase

  private static let turn: Double = 1.1

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion || scenePhase != .active)) { context in
      let turns = context.date.timeIntervalSinceReferenceDate / Self.turn
      Path(MemoraHandPath.cgPath(MemoraMarkPath.ring, scale: size / MemoraHandPath.grid))
        .fill(Color.primary, style: FillStyle(eoFill: true))
        .rotationEffect(.degrees(reduceMotion ? 0 : turns.truncatingRemainder(dividingBy: 1) * 360))
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}
