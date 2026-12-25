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
  static let heading = Font.custom("KiwiMaru-Medium", size: 17, relativeTo: .headline)
  static let recording = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark
      ? UIColor(red: 0xF0 / 255, green: 0xA1 / 255, blue: 0x8E / 255, alpha: 1)
      : UIColor(red: 0xA0 / 255, green: 0x43 / 255, blue: 0x35 / 255, alpha: 1)
  })
}
