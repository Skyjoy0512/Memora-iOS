import SwiftUI

struct AskAIHeader: View {
  @Environment(MemoraModel.self) private var model
  var onOpenSidebar: () -> Void
  var onNewChat: () -> Void
  var onHistory: () -> Void
  var onSearch: () -> Void

  /// The scope name stays in the search menu's accessibility label, but the
  /// header itself uses the same compact controls on every scope.
  private var searchLabel: String {
    model.aiPersonScopeID
      .flatMap { model.person(id: $0)?.name }
      .map { "\($0)、検索" } ?? "検索"
  }

  var body: some View {
    HStack(spacing: MemoraSpacing.sm) {
      headerButton("メニュー", icon: .line3Horizontal, action: onOpenSidebar)
      Spacer(minLength: MemoraSpacing.sm)
      Menu {
        if model.aiPersonScopeID != nil {
          Button("すべての記録の新しいチャット", icon: .squareAndPencil) { model.startNewAIChat() }
        }
        Button("検索", icon: .magnifyingglass, action: onSearch)
      } label: {
        headerGlyph(.magnifyingglass)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(searchLabel)
      .accessibilityIdentifier("ai.header.scope")
      headerButton("新しいチャット", icon: .squareAndPencil, action: onNewChat)
        .disabled(model.aiMessages.isEmpty)
      headerButton("履歴", icon: .clockArrowCirclepath, action: onHistory)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(minHeight: MemoraSpacing.touchTarget)
  }

  private func headerButton(_ title: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      headerGlyph(icon)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }

  private func headerGlyph(_ icon: MemoraIcon) -> some View {
    ToolbarIconGlyph(icon: icon)
      .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      .contentShape(Circle())
      .memoraGlass(in: Circle(), interactive: true, backed: false)
  }
}
