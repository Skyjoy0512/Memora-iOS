import UIKit

/// Navigation titles share the Kiwi Maru heading face everywhere. Applied once
/// through the shared appearance proxies so every stack and sheet follows it.
enum MemoraNavigationAppearance {
  static func configure() {
    let appearance = UINavigationBarAppearance()
    appearance.configureWithDefaultBackground()
    appearance.titleTextAttributes = [.font: scaledFont(size: 17, relativeTo: .headline)]
    appearance.largeTitleTextAttributes = [.font: scaledFont(size: 34, relativeTo: .largeTitle)]
    let proxy = UINavigationBar.appearance()
    proxy.standardAppearance = appearance
    proxy.scrollEdgeAppearance = appearance
    proxy.compactAppearance = appearance
    proxy.compactScrollEdgeAppearance = appearance
  }

  private static func scaledFont(size: CGFloat, relativeTo style: UIFont.TextStyle) -> UIFont {
    guard let base = UIFont(name: "KiwiMaru-Medium", size: size) else {
      return UIFont.preferredFont(forTextStyle: style)
    }
    return UIFontMetrics(forTextStyle: style).scaledFont(for: base)
  }
}
