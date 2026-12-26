import SwiftUI

struct MarketplaceDetailFacts: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var fields: [(String, String)]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(fields.enumerated()), id: \.offset) { index, field in
        let layout = typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.lg))
        layout {
          Text(field.0)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Text(field.1)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(field.0)、\(field.1)")
        if index < fields.count - 1 {
          MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
        }
      }
    }
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityIdentifier("marketplace.detail.facts")
  }
}
