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
              ProjectSourceRow(source: source)
              if selected.contains(source.id) {
                Image(icon: .checkmark, size: 20)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .accessibilityHidden(true)
              }
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(isSaving || !canEdit)
          .accessibilityAddTraits(selected.contains(source.id) ? [.isSelected] : [])
          .accessibilityHint("タップでこのフォルダから参照する資料を選択・解除します")
        }
      } header: {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          Text("資料")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text("\(selected.count)件")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        .textCase(nil)
      } footer: {
        Text("資料はコピーされません。元の資料をこのフォルダから参照できるようにします。")
      }
    }
    .searchable(text: $query, prompt: "資料を検索")
    .navigationTitle("ライブラリから追加")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .overlay {
      if failure == nil, model.space(id: projectID) == nil {
        MemoraEmptyState(
          illustration: .search,
          title: "フォルダが見つかりません",
          message: "このフォルダは削除されたか、開けなくなりました。"
        )
      } else if failure == nil, sources.isEmpty {
        MemoraEmptyState(
          illustration: .sources,
          title: "追加できる資料がありません",
          message: "ライブラリに追加できる資料がないか、すべてこのフォルダから参照済みです。"
        )
      } else if failure == nil, matching.isEmpty {
        MemoraEmptyState(
          illustration: .sources,
          title: "見つかりませんでした",
          message: "別の語句で検索してください。"
        )
      }
    }
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
        MinutesConfirmButton("追加（\(selected.count)件）") { add(selected) }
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
      failure = model.persistenceFailureMessage ?? "追加できませんでした。保存先を確認して、もう一度お試しください。"
    } else {
      failure = "\(ids.count - linked.count)件の資料を追加できませんでした。追加できた資料はこのフォルダから参照できます。"
    }
  }
}
