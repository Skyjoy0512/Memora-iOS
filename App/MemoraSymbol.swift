import SwiftUI

/// The adopted Playful Assembly symbol on its own. The supplied four-colour
/// artwork is in `MemoraSymbol.imageset`, so no screen redraws the shapes; the
/// 100×96 proportion stays proportional at every size. The pack does not
/// specify a new clear-space value, so layout padding owns the surrounding air.
struct MemoraSymbol: View {
  var width: CGFloat = 48

  var body: some View {
    Image("MemoraSymbol")
      .renderingMode(.original)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: MemoraBrandTokens.height(forWidth: width))
      .accessibilityLabel("Memora")
  }
}
