import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ProjectSourceAddSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var projectID: UUID?
  /// Retains the old draft preference; both entry points use the same editor.
  var isMemo = false
  /// Called after a successful save has closed this editor, so a surrounding
  /// intake sheet can return to the project without a second tap.
  var onSaved: (() -> Void)? = nil
  @State private var saveContext: LocalImportContext?
  @State private var hasLoadedDraft = false
  @State private var isDraftReady = false
  @State private var text = ""
  @State private var title = ""
  @State private var photos: [PhotosPickerItem] = []
  @State private var isSelectingPhotos = false
  @State private var photoContext: LocalImportContext?
  @State private var fileContext: LocalImportContext?
  @State private var isImportingFiles = false
  @State private var isMovingRecords = false
  @State private var isSaving = false
  @State private var didSave = false
  @State private var failure: String?
  @State private var importedSourceIDs: [UUID] = []
  @State private var activeDraftKey: String?
  @State private var availableDraftKeys: [String] = []
  @State private var selectedLinkProjectID: UUID?
  @ScaledMetric(relativeTo: .body) private var titleFieldMinHeight: CGFloat = 24
  @State private var isNoteFocused = false
  private var preferredDraftKey: String { "workspace.\(isMemo ? "newMemo" : "newNote").\(projectID?.uuidString ?? "library")" }
  private var draftKey: String { activeDraftKey ?? preferredDraftKey }
  /// The reason the model refused the import, if it gave one.
  private var localFailure: String? {
    model.localImportFailureMessage ?? model.persistenceFailureMessage
  }

  private var chosenDestinationID: UUID? { projectID ?? selectedLinkProjectID }

  private var destinationName: String {
    guard let id = chosenDestinationID, let space = model.space(id: id) else { return "ライブラリ" }
    return space.name
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          titleField
          notesContent
          addedSources
          if let failure { Text(failure).font(.subheadline).foregroundStyle(MemoraPalette.danger) }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: .infinity)
      }
      .background(MemoraPalette.background)
      .scrollDismissesKeyboard(.interactively)
      .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
      .disabled(!isDraftReady || isSaving || model.isRestoring || model.isStoreProtected || model.currentTeamID != nil)
      .navigationTitle("新しいノート")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
            .disabled(isSaving)
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { saveText() }
            .disabled(!isDraftReady || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
            .accessibilityIdentifier("source.add")
        }
        if availableDraftKeys.count > 1 {
          ToolbarMenuActionItem {
            Menu {
              ForEach(availableDraftKeys, id: \.self) { key in
                Button(key.contains("newMemo") ? "メモの下書き" : "資料の下書き") { switchDraft(to: key) }
              }
            } label: {
              ToolbarMenuGlyph("下書き", icon: .clockArrowCirclepath)
            }
            .accessibilityLabel("下書き")
          }
        }
      }
      .onAppear {
        guard !hasLoadedDraft else { return }
        hasLoadedDraft = true
        guard let context = LocalImportContext(projectID: projectID, in: model) else {
          failure = "この保存先では編集できません。画面を開き直してください。"
          return
        }
        saveContext = context
        restoreDrafts()
        // Wait for the sheet's presentation so the editor is in a window and
        // can actually become first responder.
        Task { @MainActor in
          try? await Task.sleep(for: .milliseconds(450))
          guard !Task.isCancelled, isDraftReady, !isNoteFocused else { return }
          isNoteFocused = true
        }
      }
      .onChange(of: text) { _, value in
        if isDraftReady, saveContext?.isCurrent(in: model) == true { DraftStore.save(value, key: draftKey) }
      }
      .onChange(of: title) { _, value in
        if isDraftReady, saveContext?.isCurrent(in: model) == true { DraftStore.save(value, key: draftKey + ".title") }
      }
      .interactiveDismissDisabled(isSaving)
      .onDisappear {
        guard didSave else { return }
        didSave = false
        onSaved?()
      }
      .fileImporter(isPresented: $isImportingFiles, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
        switch result {
        case .success(let urls):
          importFiles(urls)
        case .failure(let error):
          if (error as NSError).code != NSUserCancelledError { failure = error.memoraUserMessage }
        }
      }
      .photosPicker(isPresented: $isSelectingPhotos, selection: $photos, maxSelectionCount: 6, matching: .images)
      .onChange(of: photos) { _, items in
        guard !items.isEmpty else { return }
        let context = photoContext
        perform(dismissOnSuccess: false) {
          defer { photos = [] }
          guard let context, context.isCurrent(in: model) else { return false }
          for item in items {
            guard let id = try await model.importProjectSource(title: "写真", context: context, presentsErrorsLocally: true, waitsForPreparation: false, load: {
              try await item.loadTransferable(type: ProjectPhotoTransfer.self)?.receipt
            }) else { return false }
            rememberSources([id])
          }
          return true
        }
      }
      .sheet(isPresented: $isMovingRecords) {
        if let destination = chosenDestinationID { ProjectFilePickerSheet(spaceID: destination) }
      }
      .tint(MemoraPalette.textPrimary)
    }
    .presentationDetents([.large])
  }

  private var titleField: some View {
    ZStack(alignment: .leading) {
      if title.isEmpty {
        Text("タイトル")
          .font(MemoraTypography.noteTitle)
          .foregroundStyle(MemoraPalette.textSecondary)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      TextField("", text: $title)
        .font(MemoraTypography.noteTitle)
        .textFieldStyle(.plain)
        .frame(maxWidth: .infinity, minHeight: max(titleFieldMinHeight, MemoraSpacing.touchTarget), alignment: .leading)
        .submitLabel(.next)
        .onSubmit { isNoteFocused = true }
        .accessibilityLabel("タイトル")
        .accessibilityHint("任意項目")
    }
  }

  private var linkDestinationOptions: [MemoraMenuPickerOption<UUID?>] {
    [MemoraMenuPickerOption(value: nil, title: "ライブラリ")]
      + model.spaces.map { MemoraMenuPickerOption(value: $0.id, title: $0.name) }
  }

  private func link(for input: String) -> ProjectSourceURL.Link? {
    let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
    return try? ProjectSourceURL.normalized(trimmed)
  }

  private func linkDestinationID(for input: String) -> UUID? {
    chosenDestinationID
  }

  /// A standard source-add session on an existing local project can reference
  /// library sources without copying them. The memo-only flow stays unchanged.
  /// The captured context travels with the pushed picker so its generation is
  /// the one this editor opened with, not one minted after source selection.
  private var librarySourceDestination: (projectID: UUID, context: LocalImportContext)? {
    guard !isMemo, isDraftReady, let projectID, model.space(id: projectID) != nil,
          let saveContext, saveContext.isCurrent(in: model), !model.isStoreProtected else { return nil }
    return (projectID, saveContext)
  }

  private var notesContent: some View {
    MarkdownEditorField(markdown: $text, font: .body, minHeight: 220,
      bindsSwiftUIFocus: false, manualFocus: $isNoteFocused)
      .accessibilityLabel("ノート本文")
      .accessibilityIdentifier("source.content")
      .overlay(alignment: .topLeading) {
        if text.isEmpty && !isNoteFocused {
          Text("メモを書くか、リンクを貼り付け")
            .font(.body).foregroundStyle(MemoraPalette.textSecondary)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
      }
  }

  private var bottomBar: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: MemoraSpacing.xs) {
        destinationControl
        sourceControl
        if let destination = librarySourceDestination {
          NavigationLink {
            WorkspaceLibrarySourcePicker(projectID: destination.projectID, context: destination.context)
          } label: {
            bottomBarLabel("ライブラリ", icon: .rectangleStack)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("ライブラリから追加")
          .accessibilityIdentifier("source.library.add")
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.vertical, MemoraSpacing.xs)
    }
    .background(MemoraPalette.background.ignoresSafeArea(edges: .bottom))
    .overlay(alignment: .top) {
      Rectangle().fill(MemoraPalette.border).frame(height: 1)
    }
  }

  @ViewBuilder
  private var destinationControl: some View {
    if projectID == nil {
      Menu {
        ForEach(linkDestinationOptions) { option in
          Button {
            selectedLinkProjectID = option.value
          } label: {
            if option.value == chosenDestinationID {
              Label(option.title, icon: .checkmark)
            } else {
              Text(option.title)
            }
          }
        }
      } label: {
        bottomBarLabel("保存先：\(destinationName)", icon: .folder)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("保存先：\(destinationName)")
      .accessibilityIdentifier("source.destination")
    } else {
      bottomBarLabel("保存先：\(destinationName)", icon: .folder)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("保存先：\(destinationName)")
        .accessibilityIdentifier("source.destination")
    }
  }

  private var sourceControl: some View {
    Menu {
      Button("ファイルを追加", icon: .doc) {
        fileContext = LocalImportContext(projectID: chosenDestinationID, in: model)
        guard fileContext != nil else { failure = "保存先を確認して開き直してください。"; return }
        isImportingFiles = true
      }
      Button("写真を追加", icon: .photo) {
        photoContext = LocalImportContext(projectID: chosenDestinationID, in: model)
        guard photoContext != nil else { failure = "保存先を確認して開き直してください。"; return }
        isSelectingPhotos = true
      }
      if let currentProject = chosenDestinationID {
        Button("既存記録を移動", icon: .folder) {
          selectedLinkProjectID = currentProject
          isMovingRecords = true
        }
      }
    } label: {
      bottomBarLabel("資料", icon: .paperclip)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("資料を追加")
    .accessibilityIdentifier("source.attachments")
  }

  private func bottomBarLabel(_ title: String, icon: MemoraIcon) -> some View {
    HStack(spacing: MemoraSpacing.xxs) {
      Image(icon: icon, size: 18)
        .accessibilityHidden(true)
      Text(title)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
    }
    .padding(.horizontal, MemoraSpacing.sm)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .contentShape(Rectangle())
  }

  private var addedSources: some View {
    let sources = importedSourceIDs.compactMap { model.source(id: $0) }
    return VStack(alignment: .leading, spacing: 14) {
      if !sources.isEmpty {
        Text("追加した資料は保存済みです")
          .font(MemoraTypography.metadata).foregroundStyle(.secondary)
        ForEach(sources) { source in
          NavigationLink { ProjectSourceDetailView(sourceID: source.id) } label: {
            ProjectSourceRow(source: source)
          }
          .buttonStyle(.plain)
        }
      }
    }
  }

  private func restoreDrafts() {
    let otherKey = "workspace.\(isMemo ? "newNote" : "newMemo").\(projectID?.uuidString ?? "library")"
    var drafts: [(key: String, text: String, title: String)] = []
    for key in [preferredDraftKey, otherKey] {
      let body = DraftStore.read(key), heading = DraftStore.read(key + ".title")
      guard body != .unreadable, heading != .unreadable else {
        failure = "下書きを読み込めませんでした。元の下書きは変更していません。画面を開き直してください。"
        return
      }
      drafts.append((key, body.text ?? "", heading.text ?? ""))
    }
    let pending = drafts.filter { !$0.text.isEmpty || !$0.title.isEmpty }
    availableDraftKeys = pending.map(\.key)
    let restored = pending.first ?? drafts[0]
    activeDraftKey = restored.key
    text = restored.text
    title = restored.title
    isDraftReady = true
  }

  private func switchDraft(to key: String) {
    guard isDraftReady, !isSaving, saveContext?.isCurrent(in: model) == true, key != draftKey else { return }
    isNoteFocused = false
    do {
      try DraftStore.saveAndWait(text, key: draftKey)
      try DraftStore.saveAndWait(title, key: draftKey + ".title")
      let body = DraftStore.read(key), heading = DraftStore.read(key + ".title")
      guard body != .unreadable, heading != .unreadable else { throw CocoaError(.fileReadCorruptFile) }
      activeDraftKey = key
      text = body.text ?? ""
      title = heading.text ?? ""
      failure = nil
    } catch { failure = "下書きを切り替えられませんでした。編集中の内容は残っています。" }
  }

  private func rememberSources(_ ids: [UUID]) {
    for id in ids where !importedSourceIDs.contains(id) { importedSourceIDs.append(id) }
  }

  private func importFiles(_ urls: [URL]) {
    guard !isSaving, let context = fileContext, context.isCurrent(in: model) else { return }
    isSaving = true
    failure = nil
    Task { @MainActor in
      defer { isSaving = false }
      do {
        guard urls.count <= 10 else { failure = "一度に追加できるファイルは10件です。"; return }
        for url in urls {
          guard context.isCurrent(in: model) else { throw ProjectSourceFiles.Failure.invalidFile }
          guard let ids = try await model.importInformationSources(url, context: context, presentsErrorsLocally: true),
                !ids.isEmpty else {
            failure = localFailure ?? "保存できませんでした。保存先を確認して、もう一度お試しください。"
            return
          }
          rememberSources(ids)
        }
      } catch { failure = error.memoraUserMessage }
    }
  }

  private func saveText() {
    let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard isDraftReady, let context = saveContext, context.isCurrent(in: model) else {
      failure = "保存先が変更されました。画面を開き直してください。"
      return
    }
    guard model.isStoreWritable() else {
      failure = model.storeProtectedMessage
      return
    }
    let url = URL(string: input)
    let isLink = url?.scheme != nil && !input.contains(where: \.isWhitespace)
    let destinationID = linkDestinationID(for: input)
    if isLink {
      guard let destination = LocalImportContext(projectID: destinationID, in: model),
            destination.isCurrent(in: model) else {
        failure = "保存先が変更されました。画面を開き直してください。"
        return
      }
    }
    perform {
      guard model.isStoreWritable(), context.isCurrent(in: model) else { return false }
      if isLink {
        guard let destination = LocalImportContext(projectID: destinationID, in: model),
              destination.isCurrent(in: model) else { return false }
      }
      let draftKeys = [DraftStore.storageKey(for: draftKey), DraftStore.storageKey(for: draftKey + ".title")]
      let id: UUID?
      if isLink {
        id = try await model.addProjectLink(input, projectID: destinationID, removing: draftKeys)
      } else {
        // A note the person wrote is their own composition, so it keeps the
        // note store's size limit and its attachments. Captured text from
        // outside is what the coordinator's shorter limit applies to.
        id = try await model.addProjectNote(title: title, text: input, projectID: destinationID, presentsErrorsLocally: true,
          removing: draftKeys, attachedSourceIDs: importedSourceIDs)
      }
      guard id != nil else { return false }
      return true
    }
  }

  private func perform(dismissOnSuccess: Bool = true, _ operation: @escaping @MainActor () async throws -> Bool) {
    guard !isSaving else { return }
    isSaving = true; failure = nil
    model.localImportFailureMessage = nil
    Task { @MainActor in
      defer { isSaving = false }
      do {
        if try await operation() {
          didSave = true
          if dismissOnSuccess { dismiss() }
        }
        else { failure = localFailure ?? "保存できませんでした。保存先を確認して、もう一度お試しください。" }
      } catch { failure = error.memoraUserMessage }
    }
  }
}
