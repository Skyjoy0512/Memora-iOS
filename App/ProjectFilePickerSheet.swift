import SwiftUI

/// Adds existing Library items to a project without copying them. A recording
/// or page moves its single project; a saved source gains a project reference.
/// Library items stay in the Library after they are added.
struct ProjectFilePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var spaceID: UUID
  @State private var selected: Set<Selection> = []
  @State private var query = ""
  @State private var pendingSelection: Set<Selection>?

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
      $0.spaceID != spaceID && !$0.isProjectOnlyInLibrary
    }.filter { matches(query, title: $0.displayTitle) }
    let sources = model.projectSources.filter {
      !$0.referencesProject(spaceID) && !$0.isProjectOnlyInLibrary
    }.filter { matches(query, title: $0.title, detail: $0.summary ?? "") }
    let documents = model.documents.filter {
      $0.spaceID != spaceID && !$0.isProjectOnlyInLibrary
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
              .foregroundStyle(.red)
          }
        }
        if !meetings.isEmpty {
          Section("録音と資料") {
            ForEach(meetings) { meeting in
              row(.meeting(meeting.id), title: meeting.displayTitle,
                  detail: meeting.spaceID.flatMap { model.space(id: $0)?.name } ?? "未分類",
                  icon: .waveform, isSelected: selected.contains(.meeting(meeting.id)))
            }
          }
        }
        if !sources.isEmpty {
          Section("参考資料") {
            ForEach(sources) { source in
              row(.source(source.id), title: source.title,
                  detail: source.kindLabel, icon: source.icon,
                  isSelected: selected.contains(.source(source.id)))
            }
          }
        }
        if !documents.isEmpty {
          Section("ページ") {
            ForEach(documents) { document in
              row(.document(document.id), title: document.displayTitle,
                  detail: document.spaceID.flatMap { model.space(id: $0)?.name } ?? "未分類",
                  icon: .docText, isSelected: selected.contains(.document(document.id)))
            }
          }
        }
      }
      .overlay {
        if meetings.isEmpty && sources.isEmpty && documents.isEmpty {
          ContentUnavailableView(query.isEmpty ? "追加できる項目がありません" : "見つかりませんでした",
            icon: .folder,
            description: Text(query.isEmpty
              ? "このプロジェクトにまだ入っていないライブラリの項目がここに表示されます。"
              : "別の語句で検索してください。"))
        }
      }
      .searchable(text: $query, prompt: "タイトル・本文で検索")
      .navigationTitle("ライブラリから追加")
      .navigationBarTitleDisplayMode(.inline)
      .confirmationDialog("所属するプロジェクトを変更しますか？", isPresented: Binding(
        get: { pendingSelection != nil },
        set: { if !$0 { pendingSelection = nil } }
      ), titleVisibility: .visible) {
        Button("変更", role: .destructive) {
          if let pending = pendingSelection { add(pending) }
          pendingSelection = nil
        }
        Button("キャンセル", role: .cancel) { pendingSelection = nil }
      } message: {
        Text("すでに別のプロジェクトにある記録は、その所属を新しいプロジェクトへ変更します。記録とファイルは削除されません。")
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("追加（\(visibleSelection.count)件）") { requestAdd(visibleSelection) }
            .disabled(visibleSelection.isEmpty || model.space(id: spaceID) == nil || model.isRestoring)
        }
      }
    }
  }

  private func row(_ selection: Selection, title: String, detail: String,
                   icon: MemoraIcon, isSelected: Bool) -> some View {
    Button {
      InteractionFeedback.shared.send(.selection)
      if !selected.insert(selection).inserted { selected.remove(selection) }
    } label: {
      HStack(spacing: 12) {
        Image(icon: isSelected ? .checkmarkCircleFill : .circle)
          .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        VStack(alignment: .leading, spacing: 5) {
          Text(title)
            .font(.body.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
          Text(detail)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        Image(icon: icon, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .accessibilityHint(isSelected ? "追加する項目から外します" : "このプロジェクトに追加します")
  }

  private func matches(_ query: String, title: String, detail: String = "") -> Bool {
    query.isEmpty || title.localizedStandardContains(query) || detail.localizedStandardContains(query)
  }

  /// Filing a record that already belongs to another project changes its one
  /// project, so the screen asks first instead of moving it silently.
  private func requestAdd(_ selection: Set<Selection>) {
    let changesProject = selection.contains { item in
      switch item {
      case .meeting(let id):
        guard let current = model.meeting(id: id)?.spaceID else { return false }
        return current != spaceID
      case .document(let id):
        guard let current = model.document(id: id)?.spaceID else { return false }
        return current != spaceID
      case .source:
        return false
      }
    }
    if changesProject {
      pendingSelection = selection
      return
    }
    add(selection)
  }

  private func add(_ selection: Set<Selection>) {
    guard !selection.isEmpty else { return }
    for item in selection {
      let succeeded: Bool
      switch item {
      case .meeting(let id): succeeded = model.moveMeetings([id], to: spaceID)
      case .source(let id): succeeded = model.linkProjectSource(id, to: spaceID)
      case .document(let id): succeeded = model.moveDocument(id, to: spaceID)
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
