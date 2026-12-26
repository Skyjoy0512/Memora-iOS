import SwiftUI

/// The approved drawings, always gently moving. Use it wherever a screen shows
/// one of the large drawings; `MemoraIllustration.image` is the still version
/// for exports and for places that must not move.
struct MemoraLivingIllustration: View {
  var illustration: MemoraIllustration
  var width: CGFloat = MemoraIllustration.width

  var body: some View {
    MemoraLoopingDrawing(name: illustration.rawValue)
      .frame(maxWidth: width)
  }
}
