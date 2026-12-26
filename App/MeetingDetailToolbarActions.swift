import SwiftUI

/// Record actions stay immediately available. Share and the overflow menu
/// share one Liquid Glass capsule; while playing, the pause control keeps its
/// own circle next to it so a running recording can be paused without leaving
/// the reading position.
struct MeetingDetailToolbarActions<MenuContent: View>: ToolbarContent {
  var hasAudio: Bool
  var isPlaying: Bool
  var isRecording: Bool
  var play: () -> Void
  var share: (() -> Void)?
  @ViewBuilder var menu: () -> MenuContent

  var body: some ToolbarContent {
    if let share {
      if hasAudio, isPlaying {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing) {
          RecordPlaybackToolbarButton(isPlaying: isPlaying, isDisabled: isRecording, action: play)
        }
      }
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing, grouped: true) {
        ToolbarIconButton("共有", icon: .squareAndArrowUp, action: share)
          .accessibilityIdentifier(MemoraIcon.squareAndArrowUp.rawValue)
        menu()
      }
    } else {
      ToolbarActionItem(usesSystemBackground: false, placement: .topBarTrailing, grouped: true) {
        menu()
      }
    }
  }
}
