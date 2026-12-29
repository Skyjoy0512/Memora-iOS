import SwiftUI
import UIKit

/// The window's safe area insets.
///
/// Used to compare a global frame with the window's safe area.
enum WindowSafeArea {
  private static var window: UIWindow? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    return windows.first { $0.isKeyWindow } ?? windows.first
  }

  static var width: CGFloat { window?.bounds.width ?? 0 }

  static var insets: EdgeInsets {
    let insets = window?.safeAreaInsets ?? .zero
    return EdgeInsets(top: insets.top, leading: insets.left, bottom: insets.bottom, trailing: insets.right)
  }
}
