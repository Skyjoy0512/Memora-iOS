import SwiftUI

struct AllMeetingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var query = ""
  @State private var isNoteSelectionMode = false
  @State private var selectedMeetingIDs: Set<UUID> = []
  @State private var isNoteMovePresented = false
  @State private var noteSharePayload: NoteSharePayload?
  @State private var isNoteDeleteConfirmationPresented = false

  var body: some View {
    let meetings = filteredMeetings

    List {
      ForEach(meetings) { meeting in
        let selected = selectedMeetingIDs.contains(meeting.id)
        Button {
          if isNoteSelectionMode {
            toggleNoteSelection(meeting.id)
          } else {
            InteractionFeedback.shared.send(.tap)
            model.push(.meeting(meeting.id))
          }
        } label: {
          let folder = meeting.spaceID.flatMap { model.space(id: $0) }
          NoteListRow(
            meeting: meeting,
            folderName: folder?.name,
            folderTone: model.tone(forFolder: folder?.id),
            isSelecting: isNoteSelectionMode,
            isSelected: selected,
            highlightQuery: query,
            onSelect: { selectNote(meeting.id) },
            drawsSelectionBackground: false
          )
          .padding(.horizontal, MemoraSpacing.screen)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(isNoteSelectionMode && selected ? MemoraPalette.selection : Color.clear)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
          Button(role: .destructive) {
            model.deleteMeeting(meeting.id)
          } label: {
            Label("削除", icon: .trash)
          }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
          if !isNoteSelectionMode {
            Button {
              beginNoteSelection(meeting.id)
            } label: {
              Label("選ぶ", icon: .checkmarkCircle)
            }
            .tint(MemoraPalette.action)
            .accessibilityLabel("選ぶ")
          }
        }
        .contextMenu {
          if isNoteSelectionMode {
            Button(selected ? "選択を解除" : "選択", icon: .checkmarkCircle) {
              toggleNoteSelection(meeting.id)
            }
          } else {
            Button("開く", icon: .arrowUpRightSquare) { model.push(.meeting(meeting.id)) }
            Button("選ぶ", icon: .checkmarkCircle) { beginNoteSelection(meeting.id) }
            Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
          }
        }
        .memoraEnter()
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(MemoraPalette.background)
    .tracksRootTabScroll()
    .animation(reduceMotion ? nil : .smooth, value: meetings.map(\.id))
    .memoraScreenEntrance()
    .navigationTitle(isNoteSelectionMode ? "\(selectedMeetingIDs.count)件を選択" : "すべてのノート")
    .navigationBarBackButtonHidden(isNoteSelectionMode)
    .memoraBackButton(!isNoteSelectionMode)
    .searchable(text: $query, prompt: "タイトル、発言、決定、タスク")
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if isNoteSelectionMode {
        NoteSelectionBar(
          count: selectedMeetingIDs.count,
          onMove: { isNoteMovePresented = true },
          onShare: {
            if let payload = NoteSelectionActions.sharePayload(for: selectedMeetingIDs, in: model) {
              noteSharePayload = payload
            }
          },
          onAsk: {
            let ids = selectedMeetingIDs
            endNoteSelection()
            NoteSelectionActions.ask(about: ids, in: model)
          },
          onDelete: { isNoteDeleteConfirmationPresented = true }
        )
      }
    }
    .toolbar {
      if isNoteSelectionMode {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton("選択を終了", icon: .xmark) { endNoteSelection() }
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            InteractionFeedback.shared.send(.selection)
            selectedMeetingIDs = Set(meetings.map(\.id))
          } label: {
            Text("すべて")
              .font(MemoraTypography.rowTitle)
              .foregroundStyle(MemoraPalette.textPrimary)
              .padding(.horizontal, MemoraSpacing.md)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .contentShape(Capsule())
          }
          .buttonStyle(.plain)
          .memoraGlass(in: Capsule(), interactive: true, backed: false)
          .accessibilityLabel("すべて選ぶ")
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    .sheet(isPresented: $isNoteMovePresented) {
      BulkSpacePickerSheet(meetingIDs: selectedMeetingIDs) { endNoteSelection() }
    }
    .sheet(item: $noteSharePayload) { payload in
      ActivityView(items: payload.items) { _ in }
    }
    .alert("\(selectedMeetingIDs.count)件のノートを削除しますか？",
           isPresented: $isNoteDeleteConfirmationPresented) {
      Button("削除", role: .destructive) {
        let ids = selectedMeetingIDs
        withAnimation(reduceMotion ? nil : MemoraMotion.screen) { model.deleteMeetings(ids) }
        endNoteSelection()
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("選んだノートを「最近削除した項目」に移します。元に戻せます。")
    }
    .onChange(of: model.selectedTab) { _, _ in endNoteSelection() }
    .onDisappear { endNoteSelection() }
    .overlay {
      if meetings.isEmpty {
        MemoraEmptyState(
          illustration: query.isEmpty ? .minutes : .search,
          title: query.isEmpty ? "ノートはまだありません" : "見つかりませんでした",
          message: query.isEmpty ? "会議を録音すると、ここにノートが並びます。" : "別の語句で検索してください。"
        )
      }
    }
  }

  private func beginNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = true
      selectedMeetingIDs = [id]
      model.isFileSelectionActive = true
    }
  }

  private func toggleNoteSelection(_ id: UUID) {
    InteractionFeedback.shared.send(.selection)
    if selectedMeetingIDs.contains(id) { selectedMeetingIDs.remove(id) }
    else { selectedMeetingIDs.insert(id) }
  }

  private func selectNote(_ id: UUID) {
    if isNoteSelectionMode {
      if !selectedMeetingIDs.contains(id) { toggleNoteSelection(id) }
    } else {
      beginNoteSelection(id)
    }
  }

  private func endNoteSelection() {
    guard isNoteSelectionMode || model.isFileSelectionActive else { return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      isNoteSelectionMode = false
      selectedMeetingIDs = []
      if model.isFileSelectionActive { model.isFileSelectionActive = false }
    }
  }

  private var filteredMeetings: [Meeting] {
    guard !query.isEmpty else { return model.meetings }
    return model.meetings.filter {
      model.searchText(for: $0).localizedCaseInsensitiveContains(query)
    }
  }
}
