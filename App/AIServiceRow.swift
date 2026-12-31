import SwiftUI

/// One way to use an AI in "使うAI": a mark, a name, what runs, and either a
/// check, an arrow or a short word on the right.
struct AIServiceRow<Mark: View>: View {
  enum Trailing: Equatable { case none, arrow, check, pending, working }

  var title: String
  var detail: String?
  var trailing: Trailing = .none
  @ViewBuilder var mark: () -> Mark

  var body: some View {
    HStack(spacing: MemoraSpacing.md) {
      mark()
        .frame(width: MemoraIconMetrics.touchTarget, height: MemoraIconMetrics.touchTarget)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        if let detail {
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: MemoraSpacing.sm)
      switch trailing {
      case .none:
        EmptyView()
      case .arrow:
        MemoraDisclosureArrow()
      case .check:
        Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
      case .working:
        MemoraSpinner(color: MemoraPalette.textSecondary)
      case .pending:
        Text("準備中")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.horizontal, MemoraSpacing.sm)
          .padding(.vertical, MemoraSpacing.xxs)
          .background(MemoraPalette.selection, in: Capsule())
      }
    }
    .memoraFormRow()
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(trailing == .check ? .isSelected : [])
  }
}

/// An interface icon on the same plate size as a company's mark.
struct AIServiceIcon: View {
  var icon: MemoraIcon

  var body: some View {
    Image(icon: icon, size: 22)
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(width: MemoraIconMetrics.touchTarget, height: MemoraIconMetrics.touchTarget)
      .background(MemoraPalette.selection,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
  }
}

/// OpenAI's own mark, on the same plate as the other companies.
struct ChatGPTServiceMark: View {
  var body: some View {
    Image("chatgpt-mark")
      .renderingMode(.original)
      .resizable()
      .scaledToFit()
      .companyMarkPlate(size: MemoraIconMetrics.touchTarget)
  }
}
