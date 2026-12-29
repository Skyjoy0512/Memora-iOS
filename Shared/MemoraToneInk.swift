import SwiftUI

/// The colours that sit on one tone, already resolved for light or dark mode.
struct MemoraToneInk: Equatable, Sendable {
  var tone: MemoraTone
  var surface: Color
  var text: Color
  /// Dates, counts and other quiet text. Always at least 4.5:1 on `surface`.
  var sub: Color
  /// The small square before a folder name and the pen on the journal line,
  /// drawn on the ordinary gray page.
  var mark: Color
  var hasLightText: Bool

  /// A chip or an unselected button on top of the surface.
  var chip: Color { text.opacity(0.14) }
  var hairline: Color { text.opacity(0.28) }
}

extension MemoraTone {
  func ink(isDark: Bool, increasedContrast: Bool = false) -> MemoraToneInk {
    let values = self.values(isDark: isDark)
    return MemoraToneInk(
      tone: self,
      surface: Self.color(values.surface),
      text: Self.color(values.text),
      sub: Self.color(increasedContrast ? values.text : values.sub),
      mark: Self.color(values.mark),
      hasLightText: values.text != 0x1A1A1A
    )
  }

  private static func color(_ hex: UInt32) -> Color {
    Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
  }
}
