import SwiftUI

/// Questions to ask next, under the latest answer. Tapping one asks it.
struct AIFollowUpList: View {
  @Environment(MemoraModel.self) private var model
  var prompts: [String]
  var title = "続けて聞く"
  var onSelect: (String) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @State private var isShown = false

  var body: some View {
    let isDisabled = model.isAIChatResponding || !model.composerDraft.isEmpty
      || model.composerAttachment != nil || !model.composerMentions.isEmpty
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
        .font(MemoraTypography.metadata.weight(.medium))
        .foregroundStyle(memoraAuroraSecondary(auroraActive))
        .padding(.bottom, MemoraSpacing.xxs)
      VStack(spacing: MemoraSpacing.sm) {
        ForEach(prompts, id: \.self) { prompt in
          QuestionCard(title: prompt, compact: true) { onSelect(prompt) }
            .disabled(isDisabled)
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
