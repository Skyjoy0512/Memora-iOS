import SwiftUI

extension EnvironmentValues {
  /// The words being looked for, so each line can mark them.
  @Entry var transcriptSearchQuery = ""
}

/// Search inside one transcript: a field, how many lines have the word, and
/// the way to the next one. It lives behind 「…」 and closes with its cross.
struct TranscriptSearchBar: View {
  @Binding var search: TranscriptSearch
  var onClose: () -> Void
  @FocusState private var isFocused: Bool

  var body: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Image(icon: .magnifyingglass, size: 18)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
      TextField("文字起こしの中をさがす", text: $search.query)
        .font(MemoraTypography.body)
        .focused($isFocused)
        .submitLabel(.search)
        .autocorrectionDisabled()
        .onSubmit { search.step(1) }
        .accessibilityIdentifier("transcript.search.field")
      Text(search.label)
        .font(MemoraTypography.fact.monospacedDigit())
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize()
        .accessibilityIdentifier("transcript.search.count")
      if search.matches.count > 1 {
        stepButton("前へ", icon: .chevronUp, amount: -1)
        stepButton("次へ", icon: .chevronDown, amount: 1)
      }
      MemoraIconButton("検索を閉じる", icon: .xmark, action: onClose)
    }
    .padding(.leading, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.page)
    .background(MemoraPalette.selection, in: Capsule())
    .onAppear { isFocused = true }
  }

  private func stepButton(_ title: LocalizedStringKey, icon: MemoraIcon, amount: Int) -> some View {
    MemoraIconButton(title, icon: icon) {
      InteractionFeedback.shared.send(.selection)
      isFocused = false
      search.step(amount)
    }
  }
}
