import SwiftUI

/// A drawing that keeps going round while it can be seen. Whatever comes in
/// also leaves, so the loop has no seam. Reduce Motion and Low Power Mode show
/// the finished drawing without movement. Recording stops the loop too, so
/// the live capture screen is the only moving drawing while the mic is on.
struct MemoraLoopingDrawing: View {
  var name: String

  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraInk) private var ink
  @Environment(\.scenePhase) private var scenePhase
  @State private var isVisible = true
  @State private var start = Date.now
  @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

  var body: some View {
    if let drawing = MemoraLiveDrawing.named(name) {
      let isStill = reduceMotion || isLowPower || model.isRecording
      // The layout keeps the approved drawing's aspect ratio. A slightly
      // larger canvas is centred behind it so the mark's peak stretch has
      // empty drawing room inside the canvas without moving nearby text.
      Color.clear
        .aspectRatio(drawing.size.width / drawing.size.height, contentMode: .fit)
        .overlay {
          GeometryReader { proxy in
            let scale = proxy.size.width / drawing.size.width
            let canvasSize = CGSize(
              width: proxy.size.width + horizontalHeadroom * scale,
              height: proxy.size.height + verticalHeadroom * scale
            )
            TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill || !isVisible || scenePhase != .active)) { context in
              Canvas { canvas, size in
                drawing.draw(in: canvas, size: size,
                             elapsed: isStill ? nil : max(0, context.date.timeIntervalSince(start)),
                             on: ink)
              }
              .frame(width: canvasSize.width, height: canvasSize.height)
              .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
          }
        }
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

  /// The mark's loop stretches 7% around its lower baseline and shifts its
  /// sides a fraction of a unit at the peak. A few design units of symmetric
  /// canvas room keep the top and sides unclipped during the loop.
  private var horizontalHeadroom: CGFloat {
    name == "mark" ? 2 : 0
  }

  private var verticalHeadroom: CGFloat {
    name == "mark" ? 20 : 0
  }
}
