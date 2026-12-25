import SwiftUI

/// The wordmark and the one scoped search action. The search is an icon rather
/// than a full row so the primary navigation can start directly under the mark,
/// as in the approved frame.
struct SidebarHeaderView: View {
  var searchDestinationTitle: String
  var onSearch: () -> Void

  var body: some View {
    HStack(spacing: 0) {
      HStack(spacing: MemoraSpacing.sm) {
        MemoraSymbol(width: 40, variant: .compact)
        MemoraWordmark(width: 88)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Memora")
      .accessibilityIdentifier("sidebar.logo")
      Spacer(minLength: MemoraSpacing.sm)
      Button {
        InteractionFeedback.shared.send(.tap)
        onSearch()
      } label: {
        MemoraInterfaceIcon(icon: .magnifyingglass)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text("\(searchDestinationTitle)を検索"))
      .accessibilityIdentifier("sidebar.search")
    }
    .padding(.leading, MemoraSpacing.screen)
    .padding(.trailing, MemoraSpacing.sm)
    .padding(.top, MemoraSpacing.xs)
    .padding(.bottom, MemoraSpacing.sm)
  }
}
