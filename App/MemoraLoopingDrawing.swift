import SwiftUI

/// A drawing that keeps going round while it can be seen. Whatever comes in
/// also leaves, so the loop has no seam. Reduce Motion and Low Power Mode show
/// the finished drawing without movement. Recording stops the loop too, so
/// the live capture screen is the only moving drawing while the mic is on.
struct MemoraLoopingDrawing: View {
  var name: String

  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var isVisible = true
  @State private var start = Date.now
  @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

  var body: some View {
    if let drawing = MemoraLiveDrawing.named(name) {
      let isStill = reduceMotion || isLowPower || model.isRecording
      TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill || !isVisible || scenePhase != .active)) { context in
        Canvas { canvas, size in
          drawing.draw(in: canvas, size: size,
                       elapsed: isStill ? nil : max(0, context.date.timeIntervalSince(start)))
        }
      }
      .aspectRatio(drawing.size.width / drawing.size.height, contentMode: .fit)
      .onAppear {
        start = .now
        isVisible = true
      }
      .onDisappear { isVisible = false }
      .onScrollVisibilityChange(threshold: 0.05) { isVisible = $0 }
      .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
        .receive(on: RunLoop.main)) { _ in
        isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
      }
      .accessibilityHidden(true)
    }
  }
}
