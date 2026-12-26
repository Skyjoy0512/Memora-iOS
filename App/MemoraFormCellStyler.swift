import SwiftUI
import UIKit

/// Colours a `MemoraForm` row with the palette card through the cell's public
/// `backgroundConfiguration`. A row that opts out with
/// `.listRowBackground(Color.clear)` keeps its custom background and is left
/// untouched; section headers and footers are skipped.
struct MemoraFormCellStyler: UIViewRepresentable {
  func makeUIView(context: Context) -> StylerView { StylerView() }

  func updateUIView(_ view: StylerView, context: Context) { view.apply() }

  final class StylerView: UIView {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      apply()
    }

    override func layoutSubviews() {
      super.layoutSubviews()
      apply()
    }

    func apply() {
      var view: UIView? = superview
      while let current = view {
        let name = String(describing: type(of: current))
        if name.contains("HeaderFooter") { return }
        if let cell = current as? UICollectionViewListCell {
          guard cell.backgroundConfiguration?.customView == nil else { return }
          var configuration = cell.backgroundConfiguration
          configuration?.backgroundColor = MemoraPalette.cardUIColor
          cell.backgroundConfiguration = configuration
          return
        }
        view = current.superview
      }
    }
  }
}
