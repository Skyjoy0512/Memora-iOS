import SwiftUI

/// Pen drawings for widgets, the lock screen and the Dynamic Island. They stay
/// still: the system does not animate a Live Activity continuously.
struct MemoraWidgetRecordingDot: View {
  var size: CGFloat = 12

  var body: some View {
    Path(MemoraHandPath.cgPath(MemoraMarkPath.dot, scale: size / MemoraHandPath.grid))
      .fill(MemoraWidgetInk.recording)
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

struct MemoraWidgetVoiceLine: View {
  var isPaused = false

  var body: some View {
    GeometryReader { proxy in
      let scale = proxy.size.width / MemoraMarkPath.voiceSize.width
      Path(MemoraHandPath.cgPath(isPaused ? MemoraMarkPath.voiceResting : MemoraMarkPath.voiceSpeaking, scale: scale))
        .stroke(isPaused ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary),
                style: StrokeStyle(lineWidth: max(2, 4.6 * scale), lineCap: .round, lineJoin: .round))
    }
    .aspectRatio(MemoraMarkPath.voiceSize.width / MemoraMarkPath.voiceSize.height, contentMode: .fit)
    .accessibilityHidden(true)
  }
}

enum MemoraWidgetInk {
  static let heading = Font.headline
  static let count = Font.largeTitle.weight(.semibold)
  static let liveTime = Font.title3.monospacedDigit().weight(.semibold)
  static let ink = adaptive(light: 0x1C1A17, dark: 0xF7F4F0)
  static let card = adaptive(light: 0xFFFDFA, dark: 0x383532)
  static let secondaryText = adaptive(light: 0x69625A, dark: 0xBFB8B0)
  /// The capture card reverses the paper: dark in light mode, light in dark.
  static let inverseSurface = adaptive(light: 0x1C1A17, dark: 0xFFFDFA)
  static let inverseInk = adaptive(light: 0xFFFDFA, dark: 0x1C1A17)
  static let recording = adaptive(light: 0xA04335, dark: 0xF0A18E)

  private static func adaptive(light: UInt32, dark: UInt32) -> Color {
    Color(uiColor: UIColor { traits in
      let hex = traits.userInterfaceStyle == .dark ? dark : light
      return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                     green: CGFloat((hex >> 8) & 0xFF) / 255,
                     blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    })
  }
}
