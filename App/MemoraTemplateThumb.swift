import SwiftUI

/// まとめ方ごとの小さい紙。何が出てくるかを、選ぶ前に形で見せる。
struct MemoraTemplateThumb: View {
  /// Nil is おまかせ.
  var choice: SummaryTemplateChoice?
  var width: CGFloat = 60

  var body: some View {
    Image("TemplateThumbs/\(Self.name(of: choice))")
      .resizable()
      .aspectRatio(3 / 4, contentMode: .fit)
      .frame(width: width)
      .accessibilityHidden(true)
  }

  static func name(of choice: SummaryTemplateChoice?) -> String {
    switch choice {
    case nil: "auto"
    case .builtIn(let template): template.rawValue
    case .market: "market"
    }
  }
}

/// 「要約する」の一番上。横に並ぶ紙から、まとめ方を1つ選ぶ。
struct MemoraTemplatePicker: View {
  @Binding var selection: SummaryTemplateChoice?

  @Environment(\.dynamicTypeSize) private var typeSize

  /// おまかせ、選んでいる外部テンプレート、最初から入っている4つの順。
  private var items: [SummaryTemplateChoice?] {
    var items: [SummaryTemplateChoice?] = [nil]
    if let selection, case .market = selection { items.append(selection) }
    return items + SummaryTemplateChoice.builtInChoices.map(Optional.some)
  }

  var body: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        ForEach(Array(items.enumerated()), id: \.element) { index, item in
          let isSelected = selection == item
          Button {
            guard !isSelected else { return }
            InteractionFeedback.shared.send(.selection)
            selection = item
          } label: {
            VStack(spacing: MemoraSpacing.sm) {
              MemoraDrawnTemplateThumb(choice: item, delay: Double(index) * 0.12)
                .frame(width: 92, height: 104)
                .background(isSelected ? MemoraPalette.highlight : MemoraPalette.selection,
                            in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                .overlay {
                  if isSelected {
                    RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
                      .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
                  }
                }
              Text(item?.title ?? "おまかせ")
                .font(MemoraTypography.metadata.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(MemoraPalette.textPrimary)
                .multilineTextAlignment(.center)
            }
            .frame(width: typeSize.isAccessibilitySize ? 160 : 92)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityHint(item?.detail ?? "内容に合わせて選びます")
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
    }
    .scrollIndicators(.hidden)
  }
}
