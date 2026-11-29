import SwiftUI

/// The approved lower-case wordmark, drawn from the supplied outlined SVG.
/// A template image keeps its exact letterforms and follows the requested ink.
struct MemoraWordmark: View {
  var width: CGFloat = 118
  var color: Color = MemoraBrandColor.primary

  var body: some View {
    Image("MemoraWordmark")
      .renderingMode(.template)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * MemoraBrandTokens.wordmarkAspectRatio)
      .foregroundStyle(color)
      .accessibilityLabel("Memora")
  }
}
