import SwiftUI

struct MemoraForm<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    Form {
      content()
        .background(MemoraFormCellStyler())
        .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: MemoraSpacing.lg,
          bottom: MemoraSpacing.xs, trailing: MemoraSpacing.lg))
        .listRowSeparatorTint(MemoraPalette.border)
        .listSectionMargins(.horizontal, MemoraSpacing.lg)
    }
    .memoraGroupedList()
    .memoraAppear()
  }
}


/// Form section headings keep the old vertical rhythm while aligning at the
/// 20pt page inset (cards stay at 16pt).
struct MemoraFormHeader<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    content()
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .listRowInsets(EdgeInsets(top: MemoraSpacing.md, leading: MemoraSpacing.xs,
        bottom: MemoraSpacing.md, trailing: MemoraSpacing.lg))
  }
}

/// Form section explanations share the heading's 20pt page inset while the
/// card itself stays at 16pt.
struct MemoraFormFooter<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    content()
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: MemoraSpacing.xs,
        bottom: MemoraSpacing.md, trailing: MemoraSpacing.lg))
  }
}

extension View {
  /// Shared form-row rhythm: one-line rows are 52pt, title + one-line
  /// description rows are 68pt, and wrapped or larger content keeps at least
  /// 12pt above and below the text (4pt row inset + 8pt inner padding).
  func memoraFormRow() -> some View {
    modifier(MemoraFormRowModifier())
  }

  /// A fixed two-line row (for example a short title plus one-line detail)
  /// without the dynamic extra padding used by wrapped rows.
  func memoraFormDetailRow() -> some View {
    frame(minHeight: MemoraSpacing.formDetailContentHeight)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .memoraFormRowSeparator()
  }

  /// Keeps the card's native row separator 16pt inside the card edge.
  func memoraFormRowSeparator() -> some View {
    alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
  }
}

private struct MemoraFormRowModifier: ViewModifier {
  @State private var contentHeight: CGFloat = 0

  func body(content: Content) -> some View {
    content
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
        if abs(contentHeight - height) > 0.5 { contentHeight = height }
      }
      .padding(.vertical, contentHeight > MemoraIconMetrics.touchTarget ? MemoraSpacing.sm : 0)
      .frame(minHeight: contentHeight > MemoraIconMetrics.touchTarget
        ? 0 : (contentHeight > 28 ? MemoraSpacing.formDetailContentHeight : MemoraIconMetrics.touchTarget))
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .memoraFormRowSeparator()
  }
}
