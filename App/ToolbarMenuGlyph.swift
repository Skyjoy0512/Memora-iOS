import SwiftUI

/// The circular glass label of a toolbar Menu. The label carries the spoken
/// title (the Menu inherits it) while the glyph only supplies the 20pt icon
/// inside a 44pt circle. Inside a grouped capsule the surrounding container
/// draws the glass instead.
struct ToolbarMenuGlyph: View {
  var title: LocalizedStringKey
  var icon: MemoraIcon
  var drawsGlass: Bool
  @Environment(\.memoraToolbarControlSize) private var controlSize

  init(_ title: LocalizedStringKey, icon: MemoraIcon, drawsGlass: Bool = true) {
    self.title = title
    self.icon = icon
    self.drawsGlass = drawsGlass
  }

  @ViewBuilder
  var body: some View {
    let label = Label {
      Text(title)
    } icon: {
      ToolbarIconGlyph(icon: icon)
    }
    .labelStyle(.iconOnly)
    .frame(width: controlSize, height: controlSize)
    .contentShape(Circle())
    .accessibilityLabel(title)
    if drawsGlass {
      label.memoraGlass(in: Circle(), interactive: true, backed: false)
    } else {
      label
    }
  }
}
