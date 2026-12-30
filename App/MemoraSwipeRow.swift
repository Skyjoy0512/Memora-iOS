import SwiftUI

/// Reveals the same right-select and left-delete actions as `List` rows on
/// screens whose mixed content stays in a `ScrollView`/`LazyVStack`.
struct MemoraSwipeRow<ID: Hashable, Content: View>: View {
  private enum Side {
    case leading
    case trailing
  }

  var id: ID
  @Binding var openID: ID?
  var leading: MemoraSwipeAction?
  var trailing: MemoraSwipeAction?
  var surface: Color = MemoraPalette.background
  @ViewBuilder var content: () -> Content

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Falls back to zero by itself when the scroll view takes the touch over,
  /// so a row can never stay half open.
  @GestureState(resetTransaction: Transaction(animation: MemoraMotion.control))
  private var dragOffset: CGFloat = 0
  @State private var openedSide = Side.leading

  private let actionWidth = MemoraSpacing.page * 2

  @ViewBuilder var body: some View {
    if leading == nil && trailing == nil {
      content()
    } else {
      swipeableContent
    }
  }

  private var swipeableContent: some View {
    withAccessibilityActions(
      content()
        .background(offset == 0 ? Color.clear : surface)
        .overlay {
          // While a row is open, a tap on it closes it instead of opening the note.
          if restingOffset != 0 {
            Color.clear
              .contentShape(Rectangle())
              .onTapGesture { close() }
              .accessibilityHidden(true)
          }
        }
        .offset(x: offset)
    )
    .background(alignment: .leading) {
      if offset > 0, let leading {
        actionButton(leading)
          .frame(width: actionWidth)
      }
    }
    .background(alignment: .trailing) {
      if offset < 0, let trailing {
        actionButton(trailing)
          .frame(width: actionWidth)
      }
    }
    .clipped()
    .simultaneousGesture(swipeGesture)
  }

  private func close() {
    withAnimation(reduceMotion ? nil : MemoraMotion.control) { openID = nil }
  }

  private var restingOffset: CGFloat {
    guard openID == id else { return 0 }
    switch openedSide {
    case .leading:
      return leading == nil ? 0 : actionWidth
    case .trailing:
      return trailing == nil ? 0 : -actionWidth
    }
  }

  private var offset: CGFloat {
    let raw = restingOffset + dragOffset
    if raw > 0 { return leading == nil ? 0 : min(raw, actionWidth) }
    if raw < 0 { return trailing == nil ? 0 : max(raw, -actionWidth) }
    return 0
  }

  private func actionButton(_ action: MemoraSwipeAction) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      close()
      action.action()
    } label: {
      VStack(spacing: MemoraSpacing.xs) {
        Image(icon: action.icon, size: 18)
        Text(action.title)
          .font(MemoraTypography.metadata.weight(.medium))
          .lineLimit(1)
      }
      .foregroundStyle(MemoraPalette.actionLabel)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(action.kind == .destructive ? MemoraPalette.danger : MemoraPalette.action)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(action.title)
  }

  private var swipeGesture: some Gesture {
    DragGesture(minimumDistance: 14, coordinateSpace: .local)
      .updating($dragOffset) { value, offset, _ in
        guard abs(value.translation.width) > abs(value.translation.height) else { return }
        offset = value.translation.width
      }
      .onEnded { value in
        let horizontal = abs(value.translation.width) > abs(value.translation.height)
        guard horizontal else {
          if openID == id { close() }
          return
        }
        let projected = restingOffset + value.translation.width
        let opensLeading = projected > actionWidth * 0.4 && leading != nil
        let opensTrailing = projected < -actionWidth * 0.4 && trailing != nil
        withAnimation(reduceMotion ? nil : MemoraMotion.control) {
          if opensLeading {
            openedSide = .leading
            openID = id
          } else if opensTrailing {
            openedSide = .trailing
            openID = id
          } else {
            openID = nil
          }
        }
      }
  }

  @ViewBuilder
  private func withAccessibilityActions<Row: View>(_ view: Row) -> some View {
    if let leading, let trailing {
      view
        .accessibilityAction(named: Text(leading.title)) { leading.action() }
        .accessibilityAction(named: Text(trailing.title)) { trailing.action() }
    } else if let leading {
      view.accessibilityAction(named: Text(leading.title)) { leading.action() }
    } else if let trailing {
      view.accessibilityAction(named: Text(trailing.title)) { trailing.action() }
    } else {
      view
    }
  }
}
