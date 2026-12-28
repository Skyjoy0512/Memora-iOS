import SwiftUI

/// Questions to ask next, under the latest answer. Tapping one asks it.
struct AIFollowUpList: View {
  var prompts: [String]
  var title = "続けて聞く"
  var onSelect: (String) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @State private var isShown = false

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .font(MemoraTypography.metadata.weight(.medium))
        .foregroundStyle(memoraAuroraSecondary(auroraActive))
        .padding(.bottom, MemoraSpacing.xxs)
      ForEach(Array(prompts.enumerated()), id: \.element) { index, prompt in
        Button {
          onSelect(prompt)
        } label: {
          HStack(spacing: 8) {
            Image(icon: .arrowTurnDownRight, size: 11)
              .foregroundStyle(auroraActive ? MemoraPalette.textPrimary : Color.secondary)
            Text(prompt)
              .font(.subheadline)
              .foregroundStyle(.primary)
              .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
          }
          .padding(.vertical, MemoraSpacing.sm)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if index < prompts.count - 1 {
          Divider()
        }
      }
    }
    .padding(.top, MemoraSpacing.xs)
    .opacity(isShown ? 1 : 0)
    .offset(y: isShown || reduceMotion ? 0 : 4)
    .animation(reduceMotion ? nil : MemoraMotion.standard, value: isShown)
    .onAppear { isShown = true }
  }
}
