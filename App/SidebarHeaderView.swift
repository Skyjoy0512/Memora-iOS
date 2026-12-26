import SwiftUI

/// The mark, the wordmark and the one scoped search action. The search is an
/// icon rather than a full row so the primary navigation can start directly
/// under the header, as in the approved frame.
struct SidebarHeaderView: View {
  var searchDestinationTitle: String
  var onSearch: () -> Void

  var body: some View {
    HStack(spacing: 0) {
      HStack(spacing: MemoraSpacing.xs) {
        MemoraSymbol(width: 40, variant: .compact)
        Text("Memora")
          .font(MemoraTypography.screenTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Memora")
      .accessibilityIdentifier("sidebar.logo")
      Spacer(minLength: MemoraSpacing.sm)
      Button {
        InteractionFeedback.shared.send(.tap)
        onSearch()
      } label: {
        Image(icon: .magnifyingglass, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text("\(searchDestinationTitle)を検索"))
      .accessibilityIdentifier("sidebar.search")
    }
    .padding(.leading, MemoraSpacing.xxl)
    .padding(.trailing, MemoraSpacing.md)
    .padding(.top, MemoraSpacing.sm)
    .padding(.bottom, MemoraSpacing.xs)
  }
}
