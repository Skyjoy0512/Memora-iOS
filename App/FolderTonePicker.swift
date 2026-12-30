import SwiftUI

/// The seven folder colours in one row. The name of a colour is read out, so
/// choosing never depends on seeing it.
struct FolderTonePicker: View {
  @Binding var selection: MemoraTone
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: typeSize.isAccessibilitySize ? 4 : 7)
    LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(MemoraTone.folderCases) { tone in
        let isSelected = selection == tone
        Button {
          guard !isSelected else { return }
          InteractionFeedback.shared.send(.selection)
          withAnimation(reduceMotion ? nil : MemoraMotion.control) { selection = tone }
        } label: {
          MemoraToneFill(tone: tone)
            .frame(width: 32, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.swatch, style: .continuous))
            .padding(MemoraSpacing.xs)
            .overlay {
              if isSelected {
                RoundedRectangle(cornerRadius: MemoraRadius.swatchRing, style: .continuous)
                  .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
              }
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("色 \(tone.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("folder.tone.\(tone.rawValue)")
      }
    }
  }
}

/// How the folder will look in the Library, while its name, colour and symbol
/// are being chosen.
struct FolderLookPreview: View {
  var name: String
  var symbol: FolderIcon
  var tone: MemoraTone

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text(name.isEmpty ? "フォルダ名" : name)
        .memoraCalmTitle(28)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .opacity(name.isEmpty ? 0.45 : 1)
      Spacer(minLength: MemoraSpacing.md)
      MemoraFolderMotionGlyph(symbol: symbol.rawValue, size: 56, arrivalDelay: 0.05, replayKey: tone.rawValue)
    }
    .padding(MemoraSpacing.xl)
    .frame(maxWidth: .infinity, minHeight: 176, alignment: .topLeading)
    .memoraTone(tone)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("見本、\(name.isEmpty ? "フォルダ名" : name)、色 \(tone.name)、\(symbol.accessibilityName)")
  }
}
