import SwiftUI

struct AskAIHeader: View {
  @Environment(MemoraModel.self) private var model
  var onOpenSidebar: () -> Void
  var onNewChat: () -> Void
  var onHistory: () -> Void
  var onSearch: () -> Void

  /// A person scope still names the person; the global scope uses the search
  /// glyph instead of repeating the app name in the header.
  private var scopeTitle: String? {
    model.aiPersonScopeID.flatMap { model.person(id: $0)?.name }
  }

  var body: some View {
    HStack(spacing: MemoraSpacing.sm) {
      headerButton("メニュー", icon: .line3Horizontal, action: onOpenSidebar)
      Menu {
        if model.aiPersonScopeID != nil {
          Button("すべての記録の新しいチャット", icon: .squareAndPencil) { model.startNewAIChat() }
        }
        Button("検索", icon: .magnifyingglass, action: onSearch)
      } label: {
        Group {
          if let scopeTitle {
            Text(scopeTitle)
              .font(MemoraTypography.body.weight(.semibold))
              .lineLimit(1)
          } else {
            Image(icon: .magnifyingglass, size: MemoraIconMetrics.glyph)
          }
        }
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraQuietButtonStyle())
      .accessibilityLabel(scopeTitle.map { "\($0)、検索" } ?? "検索")
      .accessibilityIdentifier("ai.header.scope")
      headerButton("履歴", icon: .clockArrowCirclepath, action: onHistory)
      headerButton("新しいチャット", icon: .squareAndPencil, action: onNewChat)
        .disabled(model.aiMessages.isEmpty)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .frame(minHeight: 48)
  }

  private func headerButton(_ title: String, icon: MemoraIcon, action: @escaping () -> Void) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      ToolbarIconGlyph(icon: icon)
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        .memoraGlass(in: Circle(), interactive: true, backed: false)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }
}
