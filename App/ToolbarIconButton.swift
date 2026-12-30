import SwiftUI

/// Keep the spoken action even when a toolbar only displays its icon.
struct ToolbarIconButton: View {
  var title: LocalizedStringKey
  var icon: MemoraIcon
  var action: () -> Void
  @Environment(\.memoraToolbarControlSize) private var controlSize
  @State private var taps = 0

  init(_ title: LocalizedStringKey, icon: MemoraIcon, action: @escaping () -> Void) {
    self.title = title
    self.icon = icon
    self.action = action
  }

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      taps += 1
      action()
    } label: {
      MemoraTapDrawing(name: liveName, size: MemoraIconMetrics.glyph, trigger: taps) {
        ToolbarIconGlyph(icon: icon)
      }
        .frame(width: controlSize, height: controlSize)
        .contentShape(Rectangle())
    }
    .accessibilityLabel(title)
  }

  private var liveName: String {
    switch icon {
    case .bell, .bellFill: "tap-bell"
    case .trash, .trashFill: "tap-trash"
    case .arrowClockwise, .arrowTriangle2Circlepath: "tap-refresh"
    case .gearshape, .gearshapeFill: "tap-settings"
    case .speakerWave2Fill: "tap-volume"
    case .squareAndArrowDown, .arrowDownDoc: "tap-download"
    default: "top-\(icon.glyphKey)"
    }
  }
}
