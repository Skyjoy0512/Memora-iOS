import SwiftUI

/// The one functional red in the brand: a hand-inked dot, only while recording.
struct MemoraRecordingDot: View {
  var size: CGFloat = 11

  var body: some View {
    Path(MemoraHandPath.cgPath(MemoraMarkPath.dot, scale: size / MemoraHandPath.grid))
      .fill(MemoraPalette.danger)
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}
