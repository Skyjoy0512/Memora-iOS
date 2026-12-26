import SwiftUI

/// Fills the playback surface behind a transcript line from left to right as
/// the audio position advances through that line. Reads the fast-ticking time
/// in this leaf view so the rest of the transcript does not redraw per tick.
struct TranscriptSegmentPlaybackFill: View {
  var player: AudioPlayerService
  var start: TimeInterval
  var end: TimeInterval
  var reduceMotion: Bool

  var body: some View {
    GeometryReader { proxy in
      Rectangle()
        .frame(width: max(0, proxy.size.width * fraction), height: proxy.size.height)
        .frame(width: proxy.size.width, alignment: .leading)
    }
  }

  private var fraction: CGFloat {
    if reduceMotion { return 1 }
    let span = end - start
    guard span > 0.01, player.currentTime.isFinite else { return 0 }
    let value = (player.currentTime - start) / span
    return CGFloat(min(1, max(0, value)))
  }
}
