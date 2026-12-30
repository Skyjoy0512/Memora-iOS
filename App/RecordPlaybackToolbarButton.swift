import SwiftUI

/// Play/pause in the record toolbar. Keeps the existing spoken label and
/// identifier while the glyph swaps through `MemoraPlayPauseIcon`.
struct RecordPlaybackToolbarButton: View {
  var isPlaying: Bool
  var isDisabled: Bool
  var action: () -> Void
  @Environment(\.memoraToolbarControlSize) private var controlSize

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      MemoraPlayPauseIcon(isPlaying: isPlaying)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: controlSize, height: controlSize)
        .contentShape(Rectangle())
    }
    .accessibilityLabel(isPlaying ? "一時停止" : "再生")
    .accessibilityIdentifier(isPlaying ? MemoraIcon.pauseFill.rawValue : MemoraIcon.playFill.rawValue)
    .disabled(isDisabled)
  }
}
