import SwiftUI
import UIKit

/// Shows a snapshot of the previous appearance above the window and opens a
/// circular hole from the tapped point over 0.65 seconds. The snapshot lives
/// only in a passthrough overlay window and is removed when the reveal ends.
@MainActor
enum AppearanceRevealPresenter {
  private static var overlayWindow: UIWindow?
  private static var cleanupTask: Task<Void, Never>?

  static func perform(from origin: CGPoint, duration: Double = 0.65, change: () -> Void) {
    if UIAccessibility.isReduceMotionEnabled {
      change()
      return
    }
    guard let window = keyWindow(), let scene = window.windowScene,
          let snapshot = snapshotView(of: window) else {
      change()
      return
    }
    cleanup()
    let bounds = window.bounds
    let overlay = UIWindow(windowScene: scene)
    overlay.frame = bounds
    overlay.windowLevel = .alert + 1
    overlay.backgroundColor = .clear
    overlay.isOpaque = false
    overlay.isUserInteractionEnabled = false
    let controller = UIViewController()
    controller.view.backgroundColor = .clear
    controller.view.frame = bounds
    overlay.rootViewController = controller
    snapshot.frame = bounds
    controller.view.addSubview(snapshot)
    let mask = CAShapeLayer()
    mask.fillColor = UIColor.black.cgColor
    snapshot.layer.mask = mask
    let maxRadius = farthestCornerDistance(from: origin, in: bounds)
    let startPath = UIBezierPath(arcCenter: origin, radius: 0.5, startAngle: 0,
                                 endAngle: .pi * 2, clockwise: true).cgPath
    let endPath = UIBezierPath(arcCenter: origin, radius: maxRadius + 2, startAngle: 0,
                               endAngle: .pi * 2, clockwise: true).cgPath
    mask.path = startPath
    let animation = CABasicAnimation(keyPath: "path")
    animation.fromValue = startPath
    animation.toValue = endPath
    animation.duration = duration
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.isRemovedOnCompletion = false
    animation.fillMode = .forwards
    mask.add(animation, forKey: "appearanceReveal")

    overlay.isHidden = false
    overlayWindow = overlay
    change()
    cleanupTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(Int(duration * 1_000) + 80))
      guard !Task.isCancelled else { return }
      cleanup()
    }
  }

  private static func keyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    return active?.windows.first { $0.isKeyWindow } ?? active?.windows.first
  }

  private static func snapshotView(of window: UIWindow) -> UIView? {
    if let view = window.snapshotView(afterScreenUpdates: false) { return view }
    let format = UIGraphicsImageRendererFormat()
    format.scale = window.screen.scale
    let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
    }
    return UIImageView(image: image)
  }

  private static func farthestCornerDistance(from origin: CGPoint, in bounds: CGRect) -> CGFloat {
    let corners = [
      CGPoint(x: bounds.minX, y: bounds.minY),
      CGPoint(x: bounds.maxX, y: bounds.minY),
      CGPoint(x: bounds.minX, y: bounds.maxY),
      CGPoint(x: bounds.maxX, y: bounds.maxY)
    ]
    return corners.map { hypot($0.x - origin.x, $0.y - origin.y) }.max() ?? max(bounds.width, bounds.height)
  }

  private static func cleanup() {
    cleanupTask?.cancel()
    cleanupTask = nil
    overlayWindow?.isHidden = true
    overlayWindow?.rootViewController = nil
    overlayWindow = nil
  }
}
