import SwiftUI

/// Record actions stay immediately available and each control keeps its own
/// circular Liquid Glass shape rather than sharing one toolbar capsule.
struct MeetingDetailToolbarActions: ToolbarContent {
  var hasAudio: Bool
  var isPlaying: Bool
  var isRecording: Bool
  var play: () -> Void
  var share: () -> Void

  var body: some ToolbarContent {
    if hasAudio {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
        ToolbarIconButton(isPlaying ? "一時停止" : "再生", icon: isPlaying ? .pauseFill : .playFill, action: play)
          .disabled(isRecording)
          .accessibilityIdentifier(isPlaying ? MemoraIcon.pauseFill.rawValue : MemoraIcon.playFill.rawValue)
      }
    }
    ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
      ToolbarIconButton("共有", icon: .squareAndArrowUp, action: share)
        .accessibilityIdentifier(MemoraIcon.squareAndArrowUp.rawValue)
    }
  }
}
