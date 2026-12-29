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
  /// Set on a coloured card; the Dynamic Island keeps the system's colours.
  var tone: MemoraToneInk?

  var body: some View {
    GeometryReader { proxy in
      let scale = proxy.size.width / MemoraMarkPath.voiceSize.width
      Path(MemoraHandPath.cgPath(isPaused ? MemoraMarkPath.voiceResting : MemoraMarkPath.voiceSpeaking, scale: scale))
        .stroke(isPaused ? tone.map { AnyShapeStyle($0.sub) } ?? AnyShapeStyle(.secondary)
                  : tone.map { AnyShapeStyle($0.text) } ?? AnyShapeStyle(.primary),
                style: StrokeStyle(lineWidth: max(2, 4.6 * scale), lineCap: .round, lineJoin: .round))
    }
    .aspectRatio(MemoraMarkPath.voiceSize.width / MemoraMarkPath.voiceSize.height, contentMode: .fit)
    .accessibilityHidden(true)
  }
}

enum MemoraWidgetInk {
  static let heading = Font.headline
  static let title = Font.title2.weight(.medium)
  static let liveClock = Font.largeTitle.weight(.light)
  static let count = Font.largeTitle.weight(.semibold)
  static let liveTime = Font.title3.monospacedDigit().weight(.semibold)
  static let ink = adaptive(light: 0x1A1A1A, dark: 0xF5F5F5)
  static let card = adaptive(light: 0xFFFFFF, dark: 0x353535)
  static let secondaryText = adaptive(light: 0x616161, dark: 0xB9B9B9)
  /// The capture card reverses the paper: dark in light mode, light in dark.
  static let inverseSurface = adaptive(light: 0x1A1A1A, dark: 0xFFFFFF)
  static let inverseInk = adaptive(light: 0xFFFFFF, dark: 0x1A1A1A)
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

/// The one coloured widget layout: a calm title at the top, a drawing at the
/// bottom left and one quiet line at the bottom right.
struct MemoraWidgetToneCard<Mark: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  var tone: MemoraTone
  var title: String
  var detail: String
  @ViewBuilder var mark: () -> Mark

  var body: some View {
    let ink = tone.ink(isDark: colorScheme == .dark)
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(MemoraWidgetInk.title)
        .lineLimit(2)
        .minimumScaleFactor(0.75)
      Spacer(minLength: 0)
      HStack(alignment: .bottom, spacing: 6) {
        mark()
        Spacer(minLength: 0)
        Text(detail)
          .font(.footnote)
          .foregroundStyle(ink.sub)
          .multilineTextAlignment(.trailing)
          .lineLimit(2)
      }
    }
    .foregroundStyle(ink.text)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

struct MemoraWidgetToneFill: View {
  @Environment(\.colorScheme) private var colorScheme
  var tone: MemoraTone

  var body: some View { tone.ink(isDark: colorScheme == .dark).surface }
}
