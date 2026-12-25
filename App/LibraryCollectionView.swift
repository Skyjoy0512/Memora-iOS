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
  @State private var moveTarget: FolderTarget?
  @State private var relocateTarget: FolderTarget?
  @State private var shareTarget: Meeting?

  var body: some View {
    let entries = filteredEntries
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        if entries.isEmpty {
          MemoraEmptyState(
            illustration: .folder,
            title: scope.emptyTitle,
            message: scope.emptyMessage
          )
          .padding(.top, MemoraSpacing.section)
        } else {
          Text("\(entries.count)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.bottom, MemoraSpacing.sm)
          ForEach(entries) { entry in
            entryRow(entry)
          }
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .tracksRootTabScroll()
    .background(MemoraPalette.background)
    .navigationTitle(scope.title)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarActionItem(usesSystemBackground: true) {
        Picker("種類", selection: $kindFilter) {
          ForEach(LibraryKindFilter.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.menu)
        .accessibilityLabel("種類で絞り込む")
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
    let entries = scope == .unfiled ? model.unfiledEntries() : model.allLibraryEntries()
    return entries.filter { kindFilter.includes($0) }
  }

  private func entryRow(_ entry: LibraryEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      model.push(entry.route)
    } label: {
      let card = LibraryFileRow(entry: entry, folderName: folderName(entry))
      if let zoomNamespace {
        card.matchedTransitionSource(id: entry.transitionID, in: zoomNamespace)
      } else {
        card
      }
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("開く", icon: .arrowUpRightSquare) { model.push(entry.route) }
      if let target = folderTarget(entry) {
        Button("フォルダに追加", icon: .folder) { moveTarget = target }
        Button("フォルダへ移動", icon: .arrowUpRightSquare) { relocateTarget = target }
      }
      if case .meeting(let meeting) = entry {
        Button("共有", icon: .squareAndArrowUp) { shareTarget = meeting }
        Button("削除", icon: .trash, role: .destructive) { model.deleteMeeting(meeting.id) }
      }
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
