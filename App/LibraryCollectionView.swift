import SwiftUI

/// Every file, or the files that are not in any folder. Both read the same
/// shared row, so a meeting, a PDF and a generated deck keep one presentation.
struct LibraryCollectionView: View {
  enum Scope: String, Identifiable {
    case unfiled
    case all

    var id: String { rawValue }

    var title: String {
      switch self {
      case .unfiled: "未分類"
      case .all: "すべてのファイル"
      }
    }

    var emptyTitle: LocalizedStringKey {
      switch self {
      case .unfiled: "未分類のファイルはありません"
      case .all: "ファイルはまだありません"
      }
    }

    var emptyMessage: LocalizedStringKey {
      switch self {
      case .unfiled: "フォルダに入れていないノートや資料がここに表示されます。"
      case .all: "録音した会議や取り込んだ資料が、フォルダに関係なくここに並びます。"
      }
    }
  }

  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var scope: Scope
  var zoomNamespace: Namespace.ID? = nil
  @State private var kindFilter = LibraryKindFilter.all
  @State private var query = ""
  @State private var isSearching = false
  @State private var isNewestFirst = true
  @State private var moveTarget: FolderTarget?
  @State private var relocateTarget: FolderTarget?
  @State private var shareTarget: Meeting?
  @State private var isNoteSelectionMode = false
  @State private var selectedMeetingIDs: Set<UUID> = []
  @State private var isNoteMovePresented = false
  @State private var noteSharePayload: NoteSharePayload?
  @State private var isNoteDeleteConfirmationPresented = false
  @State private var openSwipeRow: String?

  var body: some View {
    let entries = filteredEntries
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        if !isNoteSelectionMode {
          MemoraSectionPicker(items: LibraryKindFilter.displayOrder, selection: $kindFilter,
                              title: \.title, compact: true, horizontalPadding: MemoraSpacing.screen)
            .memoraChipPop(isOn: kindFilter != .all)
            .padding(.top, MemoraSpacing.sm)
            .padding(.bottom, MemoraSpacing.md)
            .memoraEnter()
        }
        if entries.isEmpty {
          MemoraEmptyState(
            illustration: .folder,
            title: scope.emptyTitle,
            message: scope.emptyMessage
          )
          .padding(.top, MemoraSpacing.section)
        } else {
          HStack(alignment: .center, spacing: MemoraSpacing.sm) {
            Text(isNoteSelectionMode ? "\(selectedMeetingIDs.count)件を選択" : "\(entries.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .memoraCount(isNoteSelectionMode ? selectedMeetingIDs.count : entries.count)
            Spacer(minLength: MemoraSpacing.sm)
            if !isNoteSelectionMode {
              Menu {
                Button("新しい順", icon: .arrowDown) { isNewestFirst = true }
                Button("古い順", icon: .arrowUp) { isNewestFirst = false }
              } label: {
                HStack(spacing: MemoraSpacing.xxs) {
                  Text(isNewestFirst ? "新しい順" : "古い順")
                  Image(icon: .chevronDown, size: 14)
                }
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(minHeight: MemoraSpacing.touchTarget)
                .contentShape(Rectangle())
              }
              .accessibilityLabel("並び替え")
            } else {
              Button("すべて") {
                InteractionFeedback.shared.send(.selection)
                selectedMeetingIDs = Set(entries.compactMap { entry in
                  if case .meeting(let meeting) = entry { return meeting.id }
                  return nil
                })
              }
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(minHeight: MemoraSpacing.touchTarget)
            }
          }
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.bottom, MemoraSpacing.xs)
          .memoraEnter()
          ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
            entryRow(entry)
              .padding(.horizontal, MemoraSpacing.screen)
              .memoraEnter()
            if index < entries.count - 1 {
              MemoraRowDivider()
                .padding(.horizontal, MemoraSpacing.screen)
            }
          }
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .tracksRootTabScroll()
    .background(MemoraPalette.background)
    .navigationTitle(isNoteSelectionMode ? "\(selectedMeetingIDs.count)件を選択" : scope.title)
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(isNoteSelectionMode)
    .memoraBackButton(!isNoteSelectionMode)
    .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ファイルを検索")
    .toolbar {
      if isNoteSelectionMode {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton("選択を終了", icon: .xmark) { endNoteSelection() }
        }
      } else {
        ToolbarActionItem(usesSystemBackground: false) {
          ToolbarIconButton("ファイルを検索", icon: .magnifyingglass) { isSearching = true }
        }
        ToolbarMenuActionItem {
          Menu {
            Button("新しい順", icon: .arrowDown) { isNewestFirst = true }
            Button("古い順", icon: .arrowUp) { isNewestFirst = false }
          } label: {
            ToolbarMenuGlyph("その他", icon: .ellipsis)
          }
        }
      }
    }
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
    .sheet(item: $moveTarget) { target in
      FolderPickerSheet(target: target, initialMode: .add)
    }
    .sheet(item: $relocateTarget) { target in
      FolderPickerSheet(target: target, initialMode: .move)
    }
    .sheet(item: $shareTarget) { meeting in
      ActivityView(items: [MeetingShareItem(meeting: meeting, text: MeetingShareText.make(meeting: meeting, tasks: model.tasks))]) { _ in }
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
  }

  private var filteredEntries: [LibraryEntry] {
    let base = scope == .unfiled ? model.unfiledEntries() : model.allLibraryEntries()
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let matched = base.filter { entry in
      kindFilter.includes(entry) && (trimmed.isEmpty || entry.matches(trimmed))
    }
    return matched.sorted { first, second in
      if first.date == second.date { return first.id < second.id }
      return isNewestFirst ? first.date > second.date : first.date < second.date
    }
  }

  private func entryRow(_ entry: LibraryEntry) -> some View {
    let isMeeting: Bool = if case .meeting = entry { true } else { false }
    let selected: Bool = if case .meeting(let meeting) = entry { selectedMeetingIDs.contains(meeting.id) } else { false }
    let meetingID: UUID? = if case .meeting(let meeting) = entry { meeting.id } else { nil }
    let leadingAction: MemoraSwipeAction? = {
      guard let meetingID, !isNoteSelectionMode else { return nil }
      return MemoraSwipeAction(title: "選ぶ", icon: .checkmarkCircle) { beginNoteSelection(meetingID) }
    }()
    let trailingAction: MemoraSwipeAction? = {
      guard let meetingID, !isNoteSelectionMode else { return nil }
      return MemoraSwipeAction(title: "削除", icon: .trash, kind: .destructive) {
        model.deleteMeeting(meetingID)
      }
    }()
    @ViewBuilder func card() -> some View {
      let content = LibraryFileRow(
        entry: entry,
        folderName: folderName(entry),
        folderTone: model.tone(forFolder: entry.folderIDs.first),
        isSelecting: isNoteSelectionMode && isMeeting,
        isSelected: selected,
        onSelect: {
          if case .meeting(let meeting) = entry {
            if isNoteSelectionMode { toggleNoteSelection(meeting.id) }
            else { beginNoteSelection(meeting.id) }
          }
        }
      )
      if let zoomNamespace, !isNoteSelectionMode {
        content.memoraZoomSource(id: entry.transitionID, in: zoomNamespace)
      } else {
        content
      }
    }
    func openEntry() {
      if isNoteSelectionMode, case .meeting(let meeting) = entry {
        toggleNoteSelection(meeting.id)
      } else {
        InteractionFeedback.shared.send(.tap)
        model.push(entry.route)
      }
    }
    return MemoraSwipeRow(id: entry.id, openID: $openSwipeRow,
                          leading: leadingAction, trailing: trailingAction) {
      HStack(spacing: 0) {
        card()
          .contentShape(Rectangle())
          .onTapGesture { openEntry() }
          .accessibilityElement(children: .combine)
          .accessibilityAddTraits(.isButton)
          .accessibilityAction { openEntry() }
          .contextMenu {
            rowActions(entry)
          }

        if !isNoteSelectionMode {
          Menu {
            rowActions(entry)
          } label: {
            Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .accessibilityLabel("\(entry.title)の操作")
          .tint(MemoraPalette.textPrimary)
        }
      }
    }
  }

  @ViewBuilder
  private func rowActions(_ entry: LibraryEntry) -> some View {
    if !isNoteSelectionMode {
      Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
      if case .meeting(let meeting) = entry {
        Button("選ぶ", icon: .checkmarkCircle) { beginNoteSelection(meeting.id) }
      }
      if let target = folderTarget(entry) {
        Button("フォルダに追加", icon: .folder) { moveTarget = target }
        Button("フォルダへ移動", icon: .arrowUpRightSquare) { relocateTarget = target }
      }
      if case .meeting(let meeting) = entry {
        Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
        Divider()
        Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
      }
    } else if case .meeting(let meeting) = entry {
      Button(selectedMeetingIDs.contains(meeting.id) ? "選択を解除" : "選択", icon: .checkmarkCircle) {
        toggleNoteSelection(meeting.id)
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

  private func folderName(_ entry: LibraryEntry) -> String? {
    guard let id = entry.folderIDs.first, let folder = model.space(id: id) else { return nil }
    return folder.name
  }

  private func folderTarget(_ entry: LibraryEntry) -> FolderTarget? {
    switch entry {
    case .meeting(let meeting): .meeting(meeting.id)
    case .document(let document): .document(document.id)
    case .source(let source): .source(source.id)
    }
  }
}
