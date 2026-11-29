import SwiftUI

/// The approved symbol on its own: the open arc and the closed circle share
/// one radius and keep their 147×71 proportion. The light and dark artwork is
/// in `MemoraSymbol.imageset`, so no screen redraws the shape.
struct MemoraSymbol: View {
  /// Clear space is measured from the ink, in the same proportion as the mark.
  enum Clearspace {
    case none
    case minimum
    case standard
  }

  var width: CGFloat = 48
  var clearspace: Clearspace = .none

  var body: some View {
    Image("MemoraSymbol")
      .renderingMode(.original)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: MemoraBrandTokens.height(forWidth: width))
      .padding(inset)
      .accessibilityLabel("Memora")
  }

  private var inset: CGFloat {
    switch clearspace {
    case .none: 0
    case .minimum: MemoraBrandTokens.minimumClearspace(forWidth: width)
    case .standard: MemoraBrandTokens.standardClearspace(forWidth: width)
    }
  }
}
