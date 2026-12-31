import SwiftUI

/// Selecting notes on a screen that is not a list of files: a person's page
/// and search results. `selected` is nil while nothing is being selected.
private struct NoteSelectionHost: ViewModifier {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Binding var selected: Set<UUID>?
  /// Called before the app moves to Ask AI, so a sheet can close itself.
  var willLeave: () -> Void
  @State private var isMoving = false
  @State private var isDeleting = false
  @State private var payload: NoteSharePayload?

  func body(content: Content) -> some View {
    let ids = selected ?? []
    content
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if selected != nil {
          VStack(spacing: 0) {
            HStack {
              Text("\(ids.count)件を選択")
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textSecondary)
              Spacer(minLength: 0)
              Button("やめる") { selected = nil }
                .font(MemoraTypography.secondary.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(minHeight: MemoraSpacing.touchTarget)
            }
            .padding(.horizontal, MemoraSpacing.screen)
            .background(MemoraPalette.background)
            NoteSelectionBar(
              count: ids.count,
              onMove: { isMoving = true },
              onShare: { payload = NoteSelectionActions.sharePayload(for: ids, in: model) },
              onAsk: {
                selected = nil
                willLeave()
                NoteSelectionActions.ask(about: ids, in: model)
              },
              onDelete: { isDeleting = true }
            )
          }
        }
      }
      .sheet(isPresented: $isMoving) {
        BulkSpacePickerSheet(meetingIDs: ids) { selected = nil }
      }
      .sheet(item: $payload) { ActivityView(items: $0.items) { _ in } }
      .alert("\(ids.count)件のノートを削除しますか？", isPresented: $isDeleting) {
        Button("削除", role: .destructive) {
          withAnimation(reduceMotion ? nil : MemoraMotion.screen) { model.deleteMeetings(ids) }
          selected = nil
        }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("選んだノートを「最近削除した項目」に移します。元に戻せます。")
      }
      .onChange(of: selected == nil) { _, isOff in model.isFileSelectionActive = !isOff }
      .onDisappear { if selected != nil { selected = nil; model.isFileSelectionActive = false } }
  }
}

extension View {
  func noteSelection(_ selected: Binding<Set<UUID>?>, willLeave: @escaping () -> Void = {}) -> some View {
    modifier(NoteSelectionHost(selected: selected, willLeave: willLeave))
  }
}

/// A note row with the same swipes everywhere: right to select, left to delete.
struct NoteSwipeRow: View {
  @Environment(MemoraModel.self) private var model
  var meeting: Meeting
  @Binding var selected: Set<UUID>?
  @Binding var openRow: UUID?
  var highlightQuery = ""
  var surface: Color = MemoraPalette.background
  var inset: CGFloat = 0
  var open: () -> Void

  var body: some View {
    let folder = meeting.spaceID.flatMap { model.space(id: $0) }
    let isSelecting = selected != nil
    let isSelected = selected?.contains(meeting.id) == true
    MemoraSwipeRow(
      id: meeting.id, openID: $openRow,
      leading: isSelecting ? nil : MemoraSwipeAction(title: "選ぶ", icon: .checkmarkCircle) { selected = [meeting.id] },
      trailing: isSelecting ? nil : MemoraSwipeAction(title: "削除", icon: .trash, kind: .destructive) { model.deleteMeeting(meeting.id) },
      surface: surface
    ) {
      NoteListRow(meeting: meeting, folderName: folder?.name, folderTone: model.tone(forFolder: folder?.id),
                  isSelecting: isSelecting, isSelected: isSelected, highlightQuery: highlightQuery)
        .padding(.horizontal, inset)
        .contentShape(Rectangle())
        .onTapGesture { press(isSelected: isSelected) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { press(isSelected: isSelected) }
        .contextMenu {
          if !isSelecting {
            Button("開く", icon: .arrowUpRightSquare, action: open)
            Button("選ぶ", icon: .checkmarkCircle) { selected = [meeting.id] }
            Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
          }
        }
    }
  }

  private func press(isSelected: Bool) {
    if selected == nil {
      InteractionFeedback.shared.send(.tap)
      open()
    } else {
      InteractionFeedback.shared.send(.selection)
      if isSelected { selected?.remove(meeting.id) } else { selected?.insert(meeting.id) }
    }
  }
}
