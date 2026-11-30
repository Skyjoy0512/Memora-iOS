import SwiftUI

struct RootTabQuickMenu: View {
  var actions: [RootTabQuickAction]
  var maxHeight: CGFloat
  var interaction: RootTabInteraction
  var onAction: (RootTabQuickAction) -> Void

  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .body) private var rowHeight = MemoraSpacing.touchTarget
  @ScaledMetric(relativeTo: .body) private var twoLineHeight: CGFloat = 54
  @AccessibilityFocusState(for: .voiceOver) private var focused: RootTabQuickAction?

  var body: some View {
    let height = max(MemoraSpacing.touchTarget, typeSize.isAccessibilitySize ? twoLineHeight : rowHeight)
    let totalHeight = height * CGFloat(actions.count) + 16
    Group {
      if totalHeight > maxHeight {
        ScrollView {
          rows(height: height)
        }
        .frame(height: maxHeight)
      } else {
        rows(height: height)
      }
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { interaction.menuBounds = $0 }
    .accessibilityAction(.escape, interaction.cancel)
    .task(id: actions) { focused = actions.first }
  }

  private func rows(height: CGFloat) -> some View {
    VStack(spacing: 0) {
      ForEach(actions) { action in
        Button {
          if interaction.take(action) { onAction(action) }
        } label: {
          HStack(spacing: MemoraSpacing.sm) {
            Image(icon: action.icon)
              .accessibilityHidden(true)
            Text(action.title)
              .font(.body)
              .lineLimit(2)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.md)
          .frame(height: height)
          .background {
            if interaction.highlightedAction == action {
              Capsule().fill(MemoraPalette.selection)
                .padding(.vertical, 2)
            }
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityFocused($focused, equals: action)
        .accessibilityIdentifier("quickTabAction.\(action.rawValue)")
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
          interaction.actionFrames[action] = $0
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.sm)
    .padding(.vertical, MemoraSpacing.sm)
  }
}
