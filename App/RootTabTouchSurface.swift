import SwiftUI
import UIKit

struct RootTabTouchSurface: UIViewRepresentable {
  var frame: CGRect
  var onBegin: (CGPoint, CGRect, TimeInterval) -> Void
  var onMove: (CGPoint, TimeInterval) -> Void
  var onEnd: (CGPoint) -> Void
  var onCancel: () -> Void

  func makeUIView(context: Context) -> TouchView {
    TouchView()
  }

  func updateUIView(_ view: TouchView, context: Context) {
    view.surface = self
  }

  final class TouchView: UIView {
    var surface: RootTabTouchSurface?
    private var touchesDown: Set<ObjectIdentifier> = []
    private var primary: ObjectIdentifier?

    init() {
      super.init(frame: .zero)
      backgroundColor = .clear
      isMultipleTouchEnabled = true
      accessibilityElementsHidden = true
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
      touchesDown.formUnion(touches.map(ObjectIdentifier.init))
      guard touchesDown.count == 1, let touch = touches.first, let surface else {
        reset()
        return
      }
      primary = ObjectIdentifier(touch)
      surface.onBegin(location(of: touch, in: surface.frame), surface.frame, touch.timestamp)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
      guard let touch = trackedTouch(in: touches), let surface else { return }
      surface.onMove(location(of: touch, in: surface.frame), touch.timestamp)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
      touchesDown.subtract(touches.map(ObjectIdentifier.init))
      guard let touch = trackedTouch(in: touches), let surface else { return }
      primary = nil
      surface.onEnd(location(of: touch, in: surface.frame))
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
      touchesDown.subtract(touches.map(ObjectIdentifier.init))
      reset()
    }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window == nil {
        touchesDown.removeAll()
        reset()
      }
    }

    private func trackedTouch(in touches: Set<UITouch>) -> UITouch? {
      touches.first { ObjectIdentifier($0) == primary }
    }

    private func location(of touch: UITouch, in frame: CGRect) -> CGPoint {
      let point = touch.location(in: self)
      return CGPoint(x: point.x + frame.minX, y: point.y + frame.minY)
    }

    private func reset() {
      guard primary != nil else { return }
      primary = nil
      surface?.onCancel()
    }
  }
}
