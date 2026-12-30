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
    Group {
      if typeSize.isAccessibilitySize {
        VStack(spacing: MemoraSpacing.sm) {
          ForEach(items) { item in tileButton(item, fillsHeight: false) }
        }
      } else {
        // Grid rows take the height of their tallest tile, so the two on
        // each line agree even when one value wraps onto another line.
        Grid(horizontalSpacing: MemoraSpacing.sm, verticalSpacing: MemoraSpacing.sm) {
          ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
            GridRow {
              ForEach(row) { item in tileButton(item, fillsHeight: true) }
            }
          }
        }
      }
    }
  }

  private var rows: [[Item]] {
    stride(from: 0, to: items.count, by: 2).map { start in
      Array(items[start..<min(start + 2, items.count)])
    }
  }

  private func tileButton(_ item: Item, fillsHeight: Bool) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      open(item.category)
    } label: {
      tile(item, fillsHeight: fillsHeight)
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

  @ViewBuilder
  private func tile(_ item: Item, fillsHeight: Bool) -> some View {
    let content = VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Image(icon: item.category.icon, size: 24)
      Spacer(minLength: MemoraSpacing.lg)
      Text(item.category.title)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
        .fixedSize(horizontal: false, vertical: true)
      Text(item.value)
        .font(MemoraTypography.rowTitle)
        .fixedSize(horizontal: false, vertical: true)
    }
    .multilineTextAlignment(.leading)
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, minHeight: 112, maxHeight: fillsHeight ? .infinity : nil,
           alignment: .topLeading)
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
