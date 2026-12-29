import SwiftUI

/// Adds existing Library items to a folder without copying them. A meeting,
/// page or source that already lives in another folder keeps that placement and
/// gains a reference here; nothing is moved or duplicated.
struct ProjectFilePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var spaceID: UUID
  @State private var selected: Set<Selection> = []
  @State private var query = ""

  private enum Selection: Hashable {
    case meeting(UUID)
    case source(UUID)
    case document(UUID)

    var id: UUID {
      switch self {
      case .meeting(let id), .source(let id), .document(let id): id
      }
    }
  }

  var body: some View {
    let meetings = model.meetings.filter {
      !$0.referencesFolder(spaceID)
    }.filter { matches(query, title: $0.displayTitle) }
    let sources = model.projectSources.filter {
      !$0.referencesProject(spaceID)
    }.filter { matches(query, title: $0.title, detail: $0.summary ?? "") }
    let documents = model.documents.filter {
      !$0.referencesFolder(spaceID)
    }.filter { matches(query, title: $0.displayTitle, detail: $0.preview) }
    let availableIDs = Set(meetings.map { Selection.meeting($0.id) })
      .union(sources.map { Selection.source($0.id) })
      .union(documents.map { Selection.document($0.id) })
    let visibleSelection = selected.intersection(availableIDs)

    NavigationStack {
      MemoraList {
        if let message = model.persistenceFailureMessage {
          Section {
            Label(message, icon: .exclamationmarkTriangle)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        if !meetings.isEmpty {
          Section {
            ForEach(meetings) { meeting in
              row(.meeting(meeting.id), title: meeting.displayTitle,
                  detail: meetingLocation(meeting.spaceID), icon: meeting.source.icon,
                  fileKind: nil, isSelected: selected.contains(.meeting(meeting.id)))
            }
          } header: {
            sectionHeader("議事録", showsCount: true, count: visibleSelection.count)
          }
        }
        if !sources.isEmpty {
          Section {
            ForEach(sources) { source in
              row(.source(source.id), title: source.title,
                  detail: sourceLocation(source), icon: source.icon,
                  fileKind: source.fileKind,
                  isSelected: selected.contains(.source(source.id)))
            }
          } header: {
            sectionHeader("資料", showsCount: meetings.isEmpty, count: visibleSelection.count)
          }
        }
        if !documents.isEmpty {
          Section {
            ForEach(documents) { document in
              row(.document(document.id), title: document.displayTitle,
                  detail: documentLocation(document), icon: document.kind.symbol,
                  fileKind: document.fileKind,
                  isSelected: selected.contains(.document(document.id)))
            }
          } header: {
            sectionHeader("成果物", showsCount: meetings.isEmpty && sources.isEmpty,
                          count: visibleSelection.count)
          }
        }
      }
      .overlay {
        if meetings.isEmpty && sources.isEmpty && documents.isEmpty {
          MemoraEmptyState(
            illustration: query.isEmpty ? .folder : .search,
            title: query.isEmpty ? "追加できる項目がありません" : "見つかりませんでした",
            message: query.isEmpty
              ? "このフォルダにまだ入っていないライブラリの項目がここに表示されます。"
              : "別の語句で検索してください。"
          )
        }
      }
      .searchable(text: $query, prompt: "タイトル・本文で検索")
      .navigationTitle("ライブラリから追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("追加（\(visibleSelection.count)件）") { add(visibleSelection) }
            .disabled(visibleSelection.isEmpty || model.space(id: spaceID) == nil || model.isRestoring)
        }
      }
    }
  }

  private func sectionHeader(_ title: String, showsCount: Bool, count: Int) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      if showsCount {
        Text("\(count)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .textCase(nil)
  }

  private func meetingLocation(_ id: UUID?) -> String {
    guard let id, let folder = model.space(id: id) else { return "未分類" }
    return folder.name
  }

  private func sourceLocation(_ source: ProjectSource) -> String {
    guard let id = source.projectID, let folder = model.space(id: id) else {
      return source.kindLabel
    }
    return "\(source.kindLabel) · \(folder.name)"
  }

  private func documentLocation(_ document: MemoraDocument) -> String {
    guard let id = document.spaceID, let folder = model.space(id: id) else { return "未分類" }
    return folder.name
  }

  private func row(_ selection: Selection, title: String, detail: String,
                   icon: MemoraIcon, fileKind: MemoraFileKind?, isSelected: Bool) -> some View {
    Button {
      InteractionFeedback.shared.send(.selection)
      if !selected.insert(selection).inserted { selected.remove(selection) }
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        MemoraFileTile(kind: fileKind, icon: icon, size: MemoraFileTile.rowSize)
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2)
          Text(detail)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if isSelected {
          Image(icon: .checkmark, size: 20)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        }
      }
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityHint(isSelected ? "追加する項目から外します" : "このフォルダに追加します")
  }

  private func matches(_ query: String, title: String, detail: String = "") -> Bool {
    query.isEmpty || title.localizedStandardContains(query) || detail.localizedStandardContains(query)
  }

  private func add(_ selection: Set<Selection>) {
    guard !selection.isEmpty else { return }
    for item in selection {
      let succeeded: Bool
      switch item {
      case .meeting(let id): succeeded = model.linkMeeting(id, toFolder: spaceID)
      case .source(let id): succeeded = model.linkProjectSource(id, to: spaceID)
      case .document(let id): succeeded = model.linkDocument(id, toFolder: spaceID)
      }
      guard succeeded else {
        InteractionFeedback.shared.send(.error)
        return
      }
    }
    InteractionFeedback.shared.send(.success)
    dismiss()
  }
}
