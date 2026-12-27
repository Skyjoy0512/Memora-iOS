import SwiftUI

struct AskAIHeader: View {
  @Environment(MemoraModel.self) private var model
  var onOpenSidebar: () -> Void
  var onNewChat: () -> Void
  var onHistory: () -> Void
  var onSearch: () -> Void
  /// The work side swaps history and new-chat for finished work and more.
  var isWorkMode = false
  var onWorkMore: (() -> Void)? = nil
  var onWorkFinished: (() -> Void)? = nil
  var workMenuActions: [WorkAction] = []

  struct WorkAction: Identifiable {
    var title: String
    var icon: MemoraIcon
    var action: () -> Void
    var id: String { title }
  }

  private var titleInset: CGFloat { MemoraSpacing.touchTarget * 2 }

  /// The scope name stays in the search menu's accessibility label, but the
  /// header itself uses the same compact controls on every scope.
  private var searchLabel: String {
    model.aiPersonScopeID
      .flatMap { model.person(id: $0)?.name }
      .map { "\($0)、検索" } ?? "検索"
  }

  var body: some View {
    ZStack {
      Text("Ask AI")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, titleInset)
        .accessibilityAddTraits(.isHeader)

      HStack(spacing: MemoraSpacing.sm) {
        glassSurface {
          Button {
            InteractionFeedback.shared.send(.tap)
            onOpenSidebar()
          } label: {
            glyph(.line3Horizontal)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("メニュー")
        }
        Spacer(minLength: MemoraSpacing.touchTarget)
        if isWorkMode {
          glassSurface {
            headerButton("終わったワーク", icon: .clockArrowCirclepath) {
              if let onWorkFinished { onWorkFinished() } else { onHistory() }
            }
          }
          if workMenuActions.isEmpty {
            glassSurface {
              headerButton("その他", icon: .ellipsis) {
                onWorkMore?()
              }
            }
          } else {
            glassSurface {
              Menu {
                ForEach(workMenuActions) { item in
                  Button(item.title, icon: item.icon) {
                    InteractionFeedback.shared.send(.tap)
                    item.action()
                  }
                }
              } label: {
                headerGlyph(.ellipsis)
              }
              .buttonStyle(.plain)
              .accessibilityLabel("その他")
            }
          }
        } else {
          if model.aiPersonScopeID != nil {
            glassSurface { personSearchButton }
          }
          glassSurface { historyButton }
          glassSurface {
            newChatButton
              .disabled(model.aiMessages.isEmpty)
          }
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
  }

  /// A person-scoped conversation keeps its search and scope reset reachable.
  private var personSearchButton: some View {
    Menu {
      Button("すべての記録の新しいチャット", icon: .squareAndPencil) { model.startNewAIChat() }
      Button("検索", icon: .magnifyingglass, action: onSearch)
    } label: {
      headerGlyph(.magnifyingglass)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(searchLabel)
    .accessibilityIdentifier("ai.header.scope")
  }

  private var newChatButton: some View {
    headerButton("新しいチャット", icon: .squareAndPencil, action: onNewChat)
  }

  private var historyButton: some View {
    headerButton("履歴", icon: .clockArrowCirclepath, action: onHistory)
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
  }

  private func glyph(_ icon: MemoraIcon) -> some View {
    headerGlyph(icon)
  }

  /// Every toolbar control owns one 44pt glass circle instead of a long pill.
  private func glassSurface<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    content()
      .memoraGlass(in: Circle(), interactive: true, backed: false)
  }
}
