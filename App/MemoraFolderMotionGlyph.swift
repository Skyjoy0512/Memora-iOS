import SwiftUI

/// A folder's symbol on a coloured surface. It moves once when the surface has
/// settled, once when another symbol is chosen and once for each tap.
struct MemoraFolderMotionGlyph: View {
  var symbol: String
  var size: CGFloat
  /// Lets a zoomed cover arrive before its symbol answers.
  var arrivalDelay: Double = 0.45
  /// A colour or other choice that also replays the glyph once.
  var replayKey = ""
  @State private var plays = 0

  var body: some View {
    Button { plays += 1 } label: {
      MemoraTapDrawing(name: symbol, size: size, trigger: plays) {
        MemoraFolderGlyph(symbol: symbol, size: size)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    // The symbol only decorates the folder's name.
    .accessibilityHidden(true)
    .task(id: "\(symbol)|\(replayKey)") {
      try? await Task.sleep(for: .seconds(arrivalDelay))
      guard !Task.isCancelled else { return }
      plays += 1
    }
  }
}
