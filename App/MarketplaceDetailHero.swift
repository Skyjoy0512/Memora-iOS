import SwiftUI

struct MarketplaceDetailHero<Action: View>: View {
  var item: MarketplaceItem
  var subtitle: String
  @ViewBuilder var action: () -> Action

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        MarketplaceItemIcon(item: item, size: 92)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(item.title)
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
          Text(subtitle)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      action()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("marketplace.detail.hero")
  }
}
