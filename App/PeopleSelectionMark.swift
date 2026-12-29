import SwiftUI

/// The trailing selection mark on a person row: filled dark circle with a
/// white check when chosen, empty outlined circle when not.
struct PeopleSelectionMark: View {
  var isSelected: Bool
  var size: CGFloat = 24

  var body: some View {
    ZStack {
      if isSelected {
        Circle().fill(MemoraPalette.action)
        Image(icon: .checkmark, size: size * 0.62)
          .foregroundStyle(MemoraPalette.actionLabel)
      } else {
        Circle().strokeBorder(MemoraPalette.textSecondary, lineWidth: 1.5)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}
