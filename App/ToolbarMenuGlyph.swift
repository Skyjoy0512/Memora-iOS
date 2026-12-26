import SwiftUI

/// The circular glass label of a toolbar Menu. The label carries the spoken
/// title (the Menu inherits it) while the glyph only supplies the 20pt icon
/// inside a 44pt circle.
struct ToolbarMenuGlyph: View {
  var title: LocalizedStringKey
  var icon: MemoraIcon
  @Environment(\.memoraToolbarControlSize) private var controlSize

  init(_ title: LocalizedStringKey, icon: MemoraIcon) {
    self.title = title
    self.icon = icon
  }

  var body: some View {
    Label {
      Text(title)
    } icon: {
      ToolbarIconGlyph(icon: icon)
    }
    .labelStyle(.iconOnly)
    .frame(width: controlSize, height: controlSize)
    .contentShape(Circle())
    .memoraGlass(in: Circle(), interactive: true, backed: false)
    .accessibilityLabel(title)
  }
}
