import SwiftUI

/// Adds existing local library sources to a project as references. The source
/// records and their files stay in place; only the project link is written.
struct WorkspaceLibrarySourcePicker: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var projectID: UUID
  /// Captured by the source editor before this picker is pushed. Reusing it
  /// keeps a restore or workspace-generation change from applying the selection.
  var context: LocalImportContext
  @State private var query = ""
  @State private var selectedIDs: Set<UUID> = []
  @State private var failure: String?
  @State private var isSaving = false

  var body: some View {
    let sources = model.projectSources.filter { !$0.referencesProject(projectID) }
    let selected = selectedIDs.intersection(Set(sources.map(\.id)))
    let matching = sources.filter {
      !CollectionSearch.hasQuery(query) ||
        CollectionSearch.matches(query, fields: [$0.title, $0.summary ?? ""])
    }
    MemoraList {
      if let failure {
        Section {
          Label(failure, icon: .exclamationmarkTriangle)
            .font(.subheadline)
            .foregroundStyle(MemoraPalette.danger)
        }
      }
      Section {
        ForEach(matching) { source in
          Button {
            InteractionFeedback.shared.send(.selection)
            if !selectedIDs.insert(source.id).inserted { selectedIDs.remove(source.id) }
          } label: {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: selected.contains(source.id) ? .checkmarkCircleFill : .circle)
                .foregroundStyle(selected.contains(source.id) ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
              ProjectSourceRow(source: source)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(isSaving || !canEdit)
          .accessibilityAddTraits(selected.contains(source.id) ? [.isSelected] : [])
          .accessibilityHint("タップでこのプロジェクトから参照する資料を選択・解除します")
        }
      } footer: {
        Text("資料はコピーされません。元の資料をこのプロジェクトから参照できるようにします。")
      }
    }
    .searchable(text: $query, prompt: "資料を検索")
    .navigationTitle("ライブラリから追加")
    .navigationBarTitleDisplayMode(.inline)
    .overlay {
      if failure == nil, model.space(id: projectID) == nil {
        ContentUnavailableView {
          Label { Text("プロジェクトが見つかりません") } icon: { Image(icon: .folder, size: 48) }
        } description: {
          Text("このプロジェクトは削除されたか、開けなくなりました。")
        }
      } else if failure == nil, sources.isEmpty {
        ContentUnavailableView {
          Label { Text("追加できる資料がありません") } icon: { Image(icon: .rectangleStack, size: 48) }
        } description: {
          Text("ライブラリに追加できる資料がないか、すべてこのプロジェクトから参照済みです。")
        }
      } else if failure == nil, matching.isEmpty {
        ContentUnavailableView.search(text: query)
      }
    }
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        Button("追加（\(selected.count)件）") { add(selected) }
          .disabled(selected.isEmpty || isSaving || !canEdit)
          .accessibilityIdentifier("source.library.confirm")
      }
    }
  }

  private var canEdit: Bool {
    context.isCurrent(in: model) && model.space(id: projectID) != nil
  }

  private func add(_ ids: Set<UUID>) {
    guard !isSaving, !ids.isEmpty else { return }
    failure = nil
    guard context.isCurrent(in: model),
          model.space(id: projectID) != nil,
          model.isStoreWritable() else {
      InteractionFeedback.shared.send(.error)
      failure = model.isStoreProtected
        ? model.storeProtectedMessage
        : "保存先が変更されました。この画面を開き直してください。"
      return
    }

    isSaving = true
    var didFail = false
    for id in ids {
      guard context.isCurrent(in: model), model.isStoreWritable() else {
        didFail = true
        break
      }
      if !model.linkProjectSource(id, to: projectID) { didFail = true }
    }
    isSaving = false

    let linked = ids.filter { model.source(id: $0)?.referencesProject(projectID) == true }
    if !didFail, linked.count == ids.count {
      InteractionFeedback.shared.send(.success)
      dismiss()
      return
    }

    InteractionFeedback.shared.send(.error)
    selectedIDs.subtract(Set(linked))
    if !context.isCurrent(in: model) {
      failure = linked.isEmpty
        ? "保存先が変更されました。この画面を開き直してください。"
        : "\(ids.count - linked.count)件の資料を追加できませんでした。保存先が変更されたため、残りは画面を開き直して追加してください。"
    } else if linked.isEmpty {
      failure = model.persistenceFailureMessage ?? "追加できませんでした。保存先を確認して再試行してください。"
    } else {
      failure = "\(ids.count - linked.count)件の資料を追加できませんでした。追加できた資料はこのプロジェクトから参照できます。"
    }
  }
}
