import SwiftUI

/// 自分のメモ: the owner's own words about someone. It stays on this page and
/// is never sent to an AI or shared.
struct PersonMemoCard: View {
  @Environment(MemoraModel.self) private var model
  var person: Person
  @State private var text = ""
  @State private var isLoaded = false
  @State private var hasFailed = false
  @State private var ownsInlineEditing = false
  @FocusState private var isEditing: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      TextField("覚えておきたいこと", text: $text, axis: .vertical)
        .font(MemoraTypography.readingBody)
        .lineSpacing(MemoraTypography.readingLineSpacing)
        .foregroundStyle(MemoraPalette.textPrimary)
        .focused($isEditing)
        .padding(.trailing, isEditing ? MemoraSpacing.touchTarget + MemoraSpacing.xxl + MemoraSpacing.xs : 0)
        .padding(MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraCard()
        .accessibilityIdentifier("person.memo")
      Text(hasFailed ? "保存できませんでした。もう一度押して直してください。" : "自分だけが見るメモです。AIにも、ほかの人にも送りません。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(hasFailed ? MemoraPalette.danger : MemoraPalette.textSecondary)
    }
    .overlay(alignment: .topTrailing) {
      if isEditing {
        Button("完了") { isEditing = false }
          .font(MemoraTypography.secondary.weight(.semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.horizontal, MemoraSpacing.md)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .memoraGlass(in: Capsule(), interactive: true, backed: false)
          .padding(.top, MemoraSpacing.xs)
          .padding(.trailing, MemoraSpacing.xs)
      }
    }
    .onAppear {
      guard !isLoaded else { return }
      text = person.memo ?? ""
      isLoaded = true
    }
    .onChange(of: isEditing) { _, editing in
      if editing {
        if !ownsInlineEditing {
          ownsInlineEditing = true
          model.inlineEditingCount += 1
        }
      } else {
        endInlineEditing()
        save()
      }
    }
    .onDisappear {
      endInlineEditing()
      save()
    }
  }

  private func endInlineEditing() {
    guard ownsInlineEditing else { return }
    ownsInlineEditing = false
    model.inlineEditingCount = max(0, model.inlineEditingCount - 1)
  }

  private func save() {
    guard isLoaded, text != (person.memo ?? "") else { return }
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    hasFailed = !model.updatePersonPage(person.id) { $0.memo = value.isEmpty ? nil : value }
  }
}
