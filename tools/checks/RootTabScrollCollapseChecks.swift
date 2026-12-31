import Foundation

@main
struct RootTabScrollCollapseChecks {
  static func main() {
    precondition(RootTabScrollCollapse.distance == 90)
    precondition(RootTabScrollCollapse.topRevealDistance == 8)
    precondition(RootTabScrollCollapse.minimumScrollableDistance == 180)
    // A lazy list whose height estimate crosses the limit mid-gesture.
    precondition(!RootTabScrollCollapse.shouldRestore(distanceFromTop: 60, maxDistance: 170, canCollapse: true))
    precondition(RootTabScrollCollapse.shouldRestore(distanceFromTop: 60, maxDistance: 190, canCollapse: false))
    precondition(RootTabScrollCollapse.shouldRestore(distanceFromTop: 4, maxDistance: 900, canCollapse: true))
    precondition(RootTabScrollCollapse.progress(current: 0.5, delta: 9, distanceFromTop: 60, previousDistance: 51,
      maxDistance: 170, canCollapse: true) == 0.6)

    // Increasing downward travel raises progress, upward travel lowers it,
    // and both clamp to 0...1.
    var progress: CGFloat = 0
    progress = RootTabScrollCollapse.progress(current: progress, delta: 45, distanceFromTop: 45,
      previousDistance: 0, maxDistance: 600) ?? progress
    precondition(abs(progress - 0.5) < 0.0001)
    progress = RootTabScrollCollapse.progress(current: progress, delta: 90, distanceFromTop: 135,
      previousDistance: 45, maxDistance: 600) ?? progress
    precondition(progress == 1)
    progress = RootTabScrollCollapse.progress(current: progress, delta: -45, distanceFromTop: 90,
      previousDistance: 135, maxDistance: 600) ?? progress
    precondition(abs(progress - 0.5) < 0.0001)
    progress = RootTabScrollCollapse.progress(current: progress, delta: -90, distanceFromTop: 0,
      previousDistance: 90, maxDistance: 600) ?? progress
    precondition(progress == 0)
    progress = RootTabScrollCollapse.progress(current: 1, delta: -200, distanceFromTop: 20,
      previousDistance: 220, maxDistance: 600) ?? 1
    precondition(progress == 0)

    // The first 8 pt from the top always snaps to the fully visible state.
    for delta in [CGFloat(-200), 0, 45, 90] {
      precondition(RootTabScrollCollapse.progress(current: 0.8, delta: delta, distanceFromTop: 8,
        previousDistance: 20, maxDistance: 600) == 0)
    }

    // Bottom rubber-band travel is ignored instead of restoring the tabs.
    precondition(RootTabScrollCollapse.progress(current: 1, delta: -16, distanceFromTop: 612,
      previousDistance: 628, maxDistance: 600) == nil)
    precondition(RootTabScrollCollapse.progress(current: 0.4, delta: 12, distanceFromTop: 604,
      previousDistance: 592, maxDistance: 600) == nil)
    let normalUp = RootTabScrollCollapse.progress(current: 0.4, delta: -18, distanceFromTop: 582,
      previousDistance: 600, maxDistance: 600)
    precondition(normalUp != nil && abs((normalUp ?? 0) - 0.2) < 0.0001)
    precondition(RootTabScrollCollapse.progress(current: 0.4, delta: 0, distanceFromTop: 300,
      previousDistance: 300, maxDistance: 600) == nil)

    // ScrollGeometry's container height excludes its content insets, so the
    // travel is content minus container rather than adding insets back in.
    precondition(RootTabScrollCollapse.maxDistance(contentHeight: 1194, containerHeight: 806) == 388)
    precondition(RootTabScrollCollapse.maxDistance(contentHeight: 489, containerHeight: 754) == 0)
    precondition(RootTabScrollCollapse.progress(current: 1, delta: -120, distanceFromTop: 403,
      previousDistance: 523, maxDistance: 388) == nil)

    // Short scrollable ranges (less than twice the collapse distance) never collapse.
    precondition(!RootTabScrollCollapse.canCollapse(maxDistance: 179))
    precondition(RootTabScrollCollapse.canCollapse(maxDistance: 180))
    precondition(RootTabScrollCollapse.progress(current: 0.7, delta: 90, distanceFromTop: 120,
      previousDistance: 30, maxDistance: 179) == 0)
    precondition(RootTabScrollCollapse.progress(current: 0, delta: 90, distanceFromTop: 120,
      previousDistance: 30, maxDistance: 180) == 1)

    // Programmatic returns to the top and content that became too short restore
    // the expanded footer even without a driving scroll delta.
    precondition(RootTabScrollCollapse.shouldRestore(distanceFromTop: 0, maxDistance: 600))
    precondition(RootTabScrollCollapse.shouldRestore(distanceFromTop: 8, maxDistance: 600))
    precondition(!RootTabScrollCollapse.shouldRestore(distanceFromTop: 8.01, maxDistance: 600))
    precondition(RootTabScrollCollapse.shouldRestore(distanceFromTop: 120, maxDistance: 179))
    precondition(!RootTabScrollCollapse.shouldRestore(distanceFromTop: 120, maxDistance: 180))

    // Settling moves to the nearest end.
    precondition(RootTabScrollCollapse.settleTarget(for: 0) == 0)
    precondition(RootTabScrollCollapse.settleTarget(for: 0.49) == 0)
    precondition(RootTabScrollCollapse.settleTarget(for: 0.5) == 1)
    precondition(RootTabScrollCollapse.settleTarget(for: 1) == 1)

    // Capture fades before the 60pt background extension reaches its 8pt gap.
    let extensionWidth: CGFloat = 60
    precondition(RootTabScrollCollapse.captureOpacity(progress: 0, extensionWidth: extensionWidth, gap: 8) == 1)
    precondition(abs(RootTabScrollCollapse.captureOpacity(progress: 0.05, extensionWidth: extensionWidth, gap: 8) - 0.625) < 0.0001)
    precondition(abs(RootTabScrollCollapse.captureOpacity(progress: 0.1, extensionWidth: extensionWidth, gap: 8) - 0.25) < 0.0001)
    precondition(RootTabScrollCollapse.captureOpacity(progress: 8.0 / 60.0, extensionWidth: extensionWidth, gap: 8) == 0)
    precondition(RootTabScrollCollapse.captureOpacity(progress: 0.5, extensionWidth: extensionWidth, gap: 8) == 0)
    precondition(RootTabScrollCollapse.captureOpacity(progress: 1, extensionWidth: 0, gap: 8) == 0)
    print("RootTabScrollCollapseChecks: passed (increase/decrease, clamp, top reveal, programmatic restore, geometry max distance, bottom bounce ignored, short list, settle direction; local fixture)")
  }
}
