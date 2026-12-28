import SwiftUI

/// 一覧とカードの左に置く、四角い白い台とアイコン。
/// ファイルは色のついた線、議事録・リンク・メモは今までの黒い線、サービスは本物のロゴ。
struct MemoraFileTile: View {
  static let rowSize: CGFloat = 40

  var kind: MemoraFileKind?
  var icon: MemoraIcon
  var serviceAssetName: String?
  var size: CGFloat = MemoraFileTile.rowSize

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous)
    glyph
      .frame(width: size, height: size)
      .background(MemoraPalette.card, in: shape)
      .overlay { shape.strokeBorder(MemoraPalette.border, lineWidth: 1) }
      .accessibilityHidden(true)
  }

  @ViewBuilder
  private var glyph: some View {
    if let serviceAssetName {
      Image(serviceAssetName)
        .renderingMode(.original)
        .resizable()
        .scaledToFit()
        .frame(width: size * 0.55, height: size * 0.55)
    } else if let kind {
      MemoraFileIcon(kind: kind, size: size * 0.6)
    } else {
      Image(icon: icon, size: size * 0.5)
        .foregroundStyle(MemoraPalette.textPrimary)
    }
  }
}
