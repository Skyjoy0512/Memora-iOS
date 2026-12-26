import SwiftUI

/// Record actions stay immediately available and each control keeps its own
/// circular Liquid Glass shape rather than sharing one toolbar capsule.
/// While playing, the pause control appears beside share so a running
/// recording can be paused without leaving the reading position.
struct MeetingDetailToolbarActions: ToolbarContent {
  var hasAudio: Bool
  var isPlaying: Bool
  var isRecording: Bool
  var play: () -> Void
  var share: () -> Void

  var body: some ToolbarContent {
    if hasAudio, isPlaying {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
        RecordPlaybackToolbarButton(isPlaying: isPlaying, isDisabled: isRecording, action: play)
      }
    }
    ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
      ToolbarIconButton("共有", icon: .squareAndArrowUp, action: share)
        .accessibilityIdentifier(MemoraIcon.squareAndArrowUp.rawValue)
    }
  }
}
