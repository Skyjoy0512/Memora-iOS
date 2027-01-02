import SwiftUI

/// The Watch screens are always black. These roles mirror DESIGN.md and the
/// screen mockup so the same meaning keeps the same colour on the wrist.
enum WatchPalette {
  static let background = Color.black
  static let textPrimary = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255)
  static let textSecondary = Color(red: 0xB9 / 255, green: 0xB9 / 255, blue: 0xB9 / 255)
  static let textDim = Color(red: 0x8C / 255, green: 0x8C / 255, blue: 0x8C / 255)
  static let wristDownText = Color(red: 0xD0 / 255, green: 0xD0 / 255, blue: 0xD0 / 255)
  static let card = Color(red: 0x35 / 255, green: 0x35 / 255, blue: 0x35 / 255)
  static let buttonPrimary = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255)
  static let buttonPrimaryText = Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1A / 255)
  static let buttonSecondary = Color(red: 0x35 / 255, green: 0x35 / 255, blue: 0x35 / 255)
  static let buttonSecondaryText = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255)
  /// On the white primary button, use the light danger role from DESIGN.md.
  static let buttonRecordingDot = Color(red: 0xA0 / 255, green: 0x43 / 255, blue: 0x35 / 255)
  /// The single red mark on the black wrist-down screen, lifted for visibility.
  static let wristDownDot = Color(red: 0xD9 / 255, green: 0x50 / 255, blue: 0x3C / 255)
  static let success = Color(red: 0x9B / 255, green: 0xC7 / 255, blue: 0x9A / 255)
  static let ringDim = Color(red: 0x8C / 255, green: 0x8C / 255, blue: 0x8C / 255)
}

/// The mockup is 416 × 496 pixels, which is 208 × 248 points on a 46 mm watch.
/// Layout numbers below use those point values and scale with the actual width.
enum WatchDesign {
  static let width: CGFloat = 208
  static let height: CGFloat = 248
  static let canvasWidth: CGFloat = 416
  static let canvasHeight: CGFloat = 496
}

/// A point size from the mockup that still follows the person's text size.
private struct WatchScaledFont: ViewModifier {
  @ScaledMetric private var scaled: CGFloat
  var weight: Font.Weight
  var scale: CGFloat

  init(size: CGFloat, weight: Font.Weight, scale: CGFloat, relativeTo style: Font.TextStyle) {
    _scaled = ScaledMetric(wrappedValue: size, relativeTo: style)
    self.weight = weight
    self.scale = scale
  }

  func body(content: Content) -> some View {
    content.font(.system(size: scaled * scale, weight: weight))
  }
}

extension View {
  func watchFont(_ size: CGFloat, weight: Font.Weight = .regular,
                 scale: CGFloat, relativeTo style: Font.TextStyle = .body) -> some View {
    modifier(WatchScaledFont(size: size, weight: weight, scale: scale, relativeTo: style))
  }
}

enum WatchFormat {
  private static let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "H:mm"
    return formatter
  }()

  /// Recording elapsed time: m:ss until an hour, then h:mm:ss.
  static func elapsed(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds))
    let hours = total / 3600
    let minutes = (total % 3600) / 60
    let secs = total % 60
    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%d:%02d", minutes, secs)
  }

  /// The long-recording reminder always shows hours: m:ss as well.
  static func hoursElapsed(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds))
    return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
  }

  /// The list shows the start time and a rounded length such as "48分".
  static func listDuration(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded()))
    if total >= 3600 {
      let hours = total / 3600
      let minutes = (total % 3600) / 60
      return minutes > 0 ? "\(hours)時間\(minutes)分" : "\(hours)時間"
    }
    if total >= 60 { return "\(total / 60)分" }
    return "\(max(1, total))秒"
  }

  static func listStart(_ date: Date) -> String {
    timeFormatter.string(from: date)
  }

  /// The wrist-down screen counts whole minutes.
  static func minutes(_ seconds: TimeInterval) -> String {
    let minutes = max(1, Int(seconds / 60))
    return "\(minutes)分"
  }

  static func stopRemainder(_ seconds: TimeInterval) -> String {
    elapsed(seconds)
  }
}
