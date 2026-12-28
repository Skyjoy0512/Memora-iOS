import SwiftUI

/// ファイルの種類を、色のついた手描きの細い線で出す。文の横など、小さい所で使う。
/// スライドはオレンジ、表は緑、文書は青、PDFは赤。ほかの会社のマークは使わない。
/// 一覧とカードでは、四角い台にのせた `MemoraFileTile` を使う。
struct MemoraFileIcon: View {
  var kind: MemoraFileKind
  var size: CGFloat = 20

  var body: some View {
    Image(kind.assetName)
      .renderingMode(.original)
      .resizable()
      .scaledToFit()
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}
