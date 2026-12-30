import SwiftUI

/// The approved drawings, always gently moving. Use it wherever a screen shows
/// one of the large drawings; `MemoraIllustration.image` is the still version
/// for exports and for places that must not move. Empty-state drawings also
/// answer a press with a small hop and pinch with a tilt that settles back.
struct MemoraLivingIllustration: View {
  var illustration: MemoraIllustration
  var width: CGFloat = MemoraIllustration.width
  var interactive = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @GestureState private var isPressed = false
  @State private var pressDepth: CGFloat = 0
  @State private var hop: CGFloat = 0
  @State private var pinchScale: CGFloat = 1
  @State private var pinchRotation: Double = 0
  @State private var resetTask: Task<Void, Never>?

  var body: some View {
    if interactive {
      drawing
        .contentShape(Rectangle())
        // Both run beside the page's own scrolling, and the press lets go by
        // itself when the page takes the finger.
        .simultaneousGesture(
          DragGesture(minimumDistance: 0)
            .updating($isPressed) { value, pressed, _ in
              pressed = hypot(value.translation.width, value.translation.height) < 10
            }
        )
        .simultaneousGesture(TapGesture().onEnded { hopOnce() })
        .onChange(of: isPressed) { _, pressed in
          withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 320, damping: 11)) {
            pressDepth = pressed && !reduceMotion ? 1 : 0
          }
        }
        .simultaneousGesture(
          MagnifyGesture(minimumScaleDelta: 0.01)
            .onChanged { value in
              guard !reduceMotion else { return }
              resetTask?.cancel()
              pinchScale = min(1.28, max(0.82, value.magnification))
              pinchRotation = Double(value.magnification - 1) * 18
            }
            .onEnded { _ in
              guard !reduceMotion else { return }
              withAnimation(.interpolatingSpring(stiffness: 160, damping: 9)) {
                pinchScale = 1
                pinchRotation = 0
              }
            }
        )
        .simultaneousGesture(
          RotateGesture(minimumAngleDelta: .degrees(1))
            .onChanged { value in
              guard !reduceMotion else { return }
              resetTask?.cancel()
              pinchRotation = max(-30, min(30, value.rotation.degrees))
            }
            .onEnded { _ in
              guard !reduceMotion else { return }
              withAnimation(.interpolatingSpring(stiffness: 160, damping: 9)) {
                pinchRotation = 0
              }
            }
        )
        .onDisappear {
          resetTask?.cancel()
          resetTask = nil
        }
    } else {
      drawing
    }
  }

  private func hopOnce() {
    guard !reduceMotion else { return }
    InteractionFeedback.shared.send(.selection)
    resetTask?.cancel()
    resetTask = Task { @MainActor in
      withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 150, damping: 10)) { hop = -14 }
      try? await Task.sleep(for: .milliseconds(110))
      withAnimation(reduceMotion ? nil : .interpolatingSpring(stiffness: 260, damping: 9)) { hop = 0 }
    }
  }

  private var drawing: some View {
    MemoraLoopingDrawing(name: illustration.rawValue)
      .frame(maxWidth: width)
      .scaleEffect(x: 1 + pressDepth * 0.16, y: 1 - pressDepth * 0.14, anchor: .bottom)
      .scaleEffect(pinchScale, anchor: .center)
      .rotationEffect(.degrees(pinchRotation))
      .offset(y: hop)
  }
}
