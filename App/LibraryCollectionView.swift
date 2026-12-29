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
      case .unfiled: "フォルダに入れていない議事録や資料がここに表示されます。"
      case .all: "録音した会議や取り込んだ資料が、フォルダに関係なくここに並びます。"
      }
    }
  }

  @Environment(MemoraModel.self) private var model
  var scope: Scope
  var zoomNamespace: Namespace.ID? = nil
  @State private var kindFilter = LibraryKindFilter.all
  @State private var query = ""
  @State private var isSearching = false
  @State private var isNewestFirst = true
  @State private var moveTarget: FolderTarget?
  @State private var relocateTarget: FolderTarget?
  @State private var shareTarget: Meeting?

  var body: some View {
    let entries = filteredEntries
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        MemoraSectionPicker(items: LibraryKindFilter.displayOrder, selection: $kindFilter,
                            title: \.title, compact: true, horizontalPadding: MemoraSpacing.screen)
          .memoraChipPop(isOn: kindFilter != .all)
          .padding(.top, MemoraSpacing.sm)
          .padding(.bottom, MemoraSpacing.md)
          .memoraEnter()
        if entries.isEmpty {
          MemoraEmptyState(
            illustration: .folder,
            title: scope.emptyTitle,
            message: scope.emptyMessage
          )
          .padding(.top, MemoraSpacing.section)
        } else {
          HStack(alignment: .center, spacing: MemoraSpacing.sm) {
            Text("\(entries.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .memoraCount(entries.count)
            Spacer(minLength: MemoraSpacing.sm)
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
    .navigationTitle(scope.title)
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "ファイルを検索")
    .toolbar {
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
    .sheet(item: $moveTarget) { target in
      FolderPickerSheet(target: target, initialMode: .add)
    }
    .sheet(item: $relocateTarget) { target in
      FolderPickerSheet(target: target, initialMode: .move)
    }
    .sheet(item: $shareTarget) { meeting in
      ActivityView(items: [MeetingShareText.make(meeting: meeting, tasks: model.tasks)]) { _ in }
    }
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
    HStack(spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        model.push(entry.route)
      } label: {
        let card = LibraryFileRow(entry: entry, folderName: folderName(entry),
                                  folderTone: model.tone(forFolder: entry.folderIDs.first))
        if let zoomNamespace {
          card.matchedTransitionSource(id: entry.transitionID, in: zoomNamespace)
        } else {
          card
        }
      }
      .buttonStyle(MemoraRowButtonStyle())
      .contextMenu {
        rowActions(entry)
      }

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

  @ViewBuilder
  private func rowActions(_ entry: LibraryEntry) -> some View {
    Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
    if let target = folderTarget(entry) {
      Button("フォルダに追加", icon: .folder) { moveTarget = target }
      Button("フォルダへ移動", icon: .arrowUpRightSquare) { relocateTarget = target }
    }
    if case .meeting(let meeting) = entry {
      Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
      Divider()
      Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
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
