import SwiftUI

struct MarketplaceShelf: View {
  private let cardRadius: CGFloat = 22
  var section: ToolsSection
  var items: [MarketplaceItem]
  var onConnectorDismiss: (() -> Void)?

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      NavigationLink { MarketplaceCatalogView(section: section) } label: {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text(section == .templates ? "テンプレート" : section.title)
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          HStack(spacing: MemoraSpacing.xxs) {
            Text("すべて")
            Image(icon: .chevronRight, size: 14)
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      }
      .accessibilityLabel("\(section.title)をすべて見る")
      .accessibilityAddTraits(.isHeader)

      if section == .templates {
        horizontalTemplates
      } else {
        ForEach(items) { item in
          MarketplaceListRow(item: item, onConnectorDismiss: onConnectorDismiss)
        }
      }
    }
    .buttonStyle(.plain)
    .padding(.horizontal, MemoraSpacing.screen)
  }

  private var horizontalTemplates: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        ForEach(items.prefix(6)) { item in
          MarketplaceItemLink(item: item) {
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              MemoraDrawnTemplateThumb(width: 68)
                .frame(width: 128, height: 128)
                .background(MemoraPalette.selection,
                            in: RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
              Text(item.title)
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
              Text(item.summary)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            }
            .frame(width: 128, alignment: .leading)
            .contentShape(Rectangle())
          }
          .accessibilityLabel(item.title)
        }
      }
    }
    .scrollIndicators(.hidden)
  }
}
