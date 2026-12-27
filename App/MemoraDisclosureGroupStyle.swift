import SwiftUI

/// The single hand-drawn disclosure arrow used by every `DisclosureGroup`.
/// One arrow only: the system indicator is replaced by the rotated glyph.
struct MemoraDisclosureGroupStyle: DisclosureGroupStyle {
  var trailingPadding: CGFloat = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          configuration.isExpanded.toggle()
        }
      } label: {
        HStack(spacing: 0) {
          configuration.label
          Spacer(minLength: MemoraSpacing.sm)
          MemoraDisclosureArrow()
            .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
            .padding(.trailing, trailingPadding)
        }
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      if configuration.isExpanded {
        // Each expanded row keeps its own action: borderless prevents a tap
        // inside the content from firing the disclosure row's button.
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          configuration.content
        }
        .buttonStyle(.borderless)
        .padding(.top, MemoraSpacing.md)
      }
    }
  }
}
