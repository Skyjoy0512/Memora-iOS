import SwiftUI

/// Four topics with their current state. A tile takes the sand colour only
/// when something is waiting to be done there.
struct SettingsOverviewTiles: View {
  struct Item: Identifiable {
    var category: SettingsCategory
    var value: String
    var needsAttention: Bool
    var id: String { category.id }
  }

  @Environment(\.dynamicTypeSize) private var typeSize
  var items: [Item]
  var open: (SettingsCategory) -> Void

  var body: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.sm),
                             count: typeSize.isAccessibilitySize ? 1 : 2),
              spacing: MemoraSpacing.sm) {
      ForEach(items) { item in
        Button {
          InteractionFeedback.shared.send(.tap)
          open(item.category)
        } label: {
          tile(item)
        }
        // A borderless style keeps each tile its own button inside a list row.
        .buttonStyle(MemoraRowButtonStyle())
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.category.title)
        .accessibilityValue(item.value)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("settings.category.\(item.category.rawValue)")
      }
    }
  }

  @ViewBuilder
  private func tile(_ item: Item) -> some View {
    let content = VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Image(icon: item.category.icon, size: 24)
      Spacer(minLength: MemoraSpacing.lg)
      Text(item.category.title)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
      Text(item.value)
        .font(MemoraTypography.rowTitle)
        .fixedSize(horizontal: false, vertical: true)
    }
    .multilineTextAlignment(.leading)
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    if item.needsAttention {
      content.memoraTone(.suna)
    } else {
      content
        .foregroundStyle(MemoraPalette.textPrimary)
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }
}
