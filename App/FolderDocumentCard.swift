import SwiftUI

/// An artifact in its folder's own list. Slides take the folder's colour; a
/// document keeps its file mark on a white card.
struct FolderDocumentCard: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var document: MemoraDocument
  var tone: MemoraTone
  /// Shown while searching, when results can come from subfolders.
  var folderName: String?

  private var kindLabel: String {
    guard document.kind == .slides else { return document.kind.label }
    return document.slides.isEmpty ? "スライド" : "スライド \(document.slides.count)枚"
  }

  var body: some View {
    let isSlides = document.kind == .slides
    let card = VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(document.displayTitle)
        .memoraCalmTitle(19)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 3)
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
      Spacer(minLength: MemoraSpacing.sm)
      HStack(alignment: .bottom, spacing: MemoraSpacing.xs) {
        if !isSlides, let fileKind = document.fileKind {
          MemoraFileIcon(kind: fileKind, size: 26)
        } else {
          Image(icon: document.kind.symbol, size: 28)
            .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        Text([folderName, kindLabel].compactMap { $0 }.joined(separator: "\n"))
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .multilineTextAlignment(.trailing)
      }
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)

    Group {
      if isSlides {
        card.memoraTone(tone)
      } else {
        card.foregroundStyle(MemoraPalette.textPrimary).memoraCard()
      }
    }
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel([document.displayTitle, kindLabel, folderName].compactMap { $0 }.joined(separator: "、"))
  }
}
