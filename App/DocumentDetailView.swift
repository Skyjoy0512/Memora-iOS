import SwiftUI
import QuickLook

/// Reads a document or flips through its slides, and shares it as PDF,
/// PowerPoint or text.
struct DocumentDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var documentID: UUID
  /// Shown with a close button when it is opened as a sheet from Ask AI.
  var showsCloseButton = false

  @State private var artifactPreview: URL?
  @State private var isEditing = false
  @State private var isMovingWorkspace = false
  @State private var isShowingHistory = false
  @State private var presentationEditRequest: PresentationEditRequest?
  @State private var isDeleteConfirmationPresented = false
  @State private var shareItems: [Any] = []
  @State private var isSharing = false
  @State private var exportErrorMessage: String?
  @State private var citedSource: ArtifactSourceTarget?
  @State private var sourceErrorMessage: String?
  @State private var deleteError = false
  @State private var pdfExport = DocumentPDFExportSession()

  var body: some View {
    Group {
      if let document = model.document(id: documentID) {
        content(document)
      } else {
        MemoraEmptyState(
          illustration: .gone,
          title: "成果物が見つかりません",
          message: "削除された可能性があります。"
        )
      }
    }
    .disabled(pdfExport.isRunning)
    .accessibilityHidden(pdfExport.isRunning)
    .overlay {
      if let progress = pdfExport.progress {
        ZStack {
          Color.black.opacity(0.08).ignoresSafeArea().accessibilityHidden(true)
          DocumentPDFExportProgressView(progress: progress) { pdfExport.cancel() }
        }
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .memoraScreenEntrance()
    .onDisappear { pdfExport.cancel() }
  }

  private func content(_ document: MemoraDocument) -> some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          header(document)
          if let name = document.artifactFileReference, let url = ProjectSourceFiles.resolve(name) {
            DocumentArtifactFileView(document: document, url: url) { artifactPreview = url }
          }
          if document.kind == .slides, document.companyTemplateID != nil {
            CompanyPresentationExportView(model: model, document: document)
            CompanyPresentationPreviewButton(model: model, document: document)
          }
          if let revisions = document.artifactHistory, !revisions.isEmpty {
            DocumentArtifactHistoryView(revisions: revisions, preview: previewRevision, share: shareRevision)
          }

          ArtifactSourcesView(provenance: document.provenance, meetingIDs: document.sourceRecordIDs ?? [],
            projectFileIDs: document.sourceProjectFileIDs ?? [])
          switch document.kind {
          case .document:
            InlineMarkdownEditor(
              text: document.markdown,
              placeholder: "タップして入力",
              rendersBlocks: true,
              draftKey: "document.\(document.id).body",
              animatesReading: true,
              onCommit: { model.updateDocument(document.id, title: document.title, body: $0, expectedUpdatedAt: document.updatedAt) }
            )
            .environment(\.openURL, OpenURLAction { url in
              guard url.scheme?.lowercased() == "memora" else { return .systemAction }
              if let target = model.documentCitationTarget(for: url, document: document) {
                citedSource = target
              } else {
                sourceErrorMessage = "この成果物の出典を確認できません。元の情報とワークスペースを確認してください。"
              }
              return .handled
            })
          case .slides:
            PresentationQualityView(document: document) { id in
              presentationEditRequest = PresentationEditRequest(document: document, initialSlideID: id)
            }
            DocumentSlidesView(document: document)
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .center)
      }
      .memoraReadingAppear()
      .scrollFocusedEditorAboveKeyboard(in: proxy)
    }
    .contentMargins(.bottom, showsCloseButton ? 0 : model.bottomContentClearance, for: .scrollContent)
    .background(MemoraPalette.background)
    .navigationTitle(document.kind == .slides ? "スライド" : "文書")
    .memoraBackButton(!showsCloseButton)
    .toolbar {
      if showsCloseButton {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }

      ToolbarMenuActionItem {
        Menu {
          if document.kind == .document {
            Button(document.companyTemplateID != nil && document.hasOutdatedArtifact ? "編集前のWordを共有" : "Wordで共有", icon: .docRichtext) { share(document, as: .word) }
          }
          if document.companyTemplateID == nil {
            Button("PDFで共有", icon: .docRichtext) { share(document, as: .pdf) }
          } else {
            Button("PDFで共有（会社書式は未対応）", icon: .docRichtext) {}
              .disabled(true)
          }
          if document.kind == .slides {
            Button(document.companyTemplateID != nil && document.hasOutdatedArtifact ? "編集前のPowerPointを共有" : "PowerPointで共有", icon: .rectangleOnRectangleAngled) { share(document, as: .powerPoint) }
          }
          Button("テキストで共有", icon: .textAlignleft) { share(document, as: .text) }
        } label: {
          ToolbarMenuGlyph("共有", icon: .squareAndArrowUp)
        }
      }

      ToolbarMenuActionItem {
        Menu {
          Button("編集", icon: .pencil) {
            if document.kind == .slides { presentationEditRequest = PresentationEditRequest(document: document) }
            else { isEditing = true }
          }
          if document.isPage == true, document.pageRevisions?.isEmpty == false {
            Button("変更履歴", icon: .clockArrowCirclepath) { isShowingHistory = true }
          }
          if document.isPage == true, model.currentTeamID == nil,
             !model.isStoreProtected, !model.isRestoring {
            Button("ワークスペースに移動", icon: .folder) { isMovingWorkspace = true }
          }
          Button("削除", icon: .trash, role: .destructive) {
            isDeleteConfirmationPresented = true
          }
        } label: {
          ToolbarMenuGlyph("その他", icon: .ellipsis)
        }
      }
    }
    .quickLookPreview($artifactPreview)
    .sheet(isPresented: $isEditing) {
      DocumentEditSheet(document: document)
    }
    .sheet(isPresented: $isMovingWorkspace) {
      DocumentSpacePickerSheet(documentID: document.id)
    }
    .sheet(isPresented: $isShowingHistory) {
      PageHistorySheet(documentID: document.id)
    }
    .sheet(item: $presentationEditRequest) { request in
      PresentationEditorView(document: request.document, initialSlideID: request.initialSlideID)
    }
    .sheet(isPresented: $isSharing, onDismiss: cleanUpShare) {
      ActivityView(items: shareItems, onComplete: { _ in cleanUpShare() })
    }
    .sheet(item: $citedSource) { target in
      ArtifactSourceDetailView(target: target, workspaceID: document.provenance?.workspaceID)
    }
    .alert("元の記録を開けません", isPresented: Binding(
      get: { sourceErrorMessage != nil },
      set: { if !$0 { sourceErrorMessage = nil } }
    )) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(sourceErrorMessage ?? "")
    }
    .confirmationDialog(
      "「\(document.displayTitle)」を削除しますか？",
      isPresented: $isDeleteConfirmationPresented,
      titleVisibility: .visible
    ) {
      Button("削除", role: .destructive) {
        if model.deleteDocument(document.id) { dismiss() } else { deleteError = true }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text(document.artifactHistory?.isEmpty == false
        ? "以前のファイルも削除します。会社テンプレートの元のファイルは残ります。元に戻せるのは、消した直後の数秒だけです。"
        : "元に戻せるのは、消した直後の数秒だけです。")
    }
    .alert("削除できませんでした", isPresented: $deleteError) {
      Button("閉じる", role: .cancel) {}
    } message: { Text("成果物は残っています。保存先を確認して、もう一度お試しください。") }
    .alert("書き出せませんでした", isPresented: Binding(
      get: { exportErrorMessage != nil },
      set: { if !$0 { exportErrorMessage = nil } }
    )) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text(exportErrorMessage ?? "")
    }
  }

  private func header(_ document: MemoraDocument) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(document.displayTitle)
        .memoraDrawingTitle()
        .foregroundStyle(MemoraPalette.textPrimary)
        .memoraTitleReveal()
        .accessibilityAddTraits(.isHeader)
      Text(caption(document))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      if let origin = document.draftOrigin {
        Text(draftReason(origin))
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("document.draftReason")
      }
      HStack(spacing: MemoraSpacing.sm) {
        Button {
          InteractionFeedback.shared.send(.tap)
          if document.kind == .slides {
            presentationEditRequest = PresentationEditRequest(document: document)
          } else {
            isEditing = true
          }
        } label: {
          HStack(spacing: MemoraSpacing.xs) {
            Image(icon: .pencil, size: 17)
            Text("直す")
          }
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 38)
          .background(MemoraPalette.card, in: Capsule())
          .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("直す")
        let revisionCount = (document.pageRevisions?.count ?? 0) + (document.artifactHistory?.count ?? 0)
        if revisionCount > 0 {
          Button {
            InteractionFeedback.shared.send(.tap)
            isShowingHistory = true
          } label: {
            HStack(spacing: MemoraSpacing.xs) {
              Image(icon: .clockArrowCirclepath, size: 17)
              Text("前の版 \(revisionCount)")
            }
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.horizontal, MemoraSpacing.lg)
            .frame(minHeight: 38)
            .background(MemoraPalette.card, in: Capsule())
            .contentShape(Capsule())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("前の版 \(revisionCount)")
        }
      }
      .memoraEnter()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraEnter()
  }

  /// Why this exists, said once in plain words.
  private func draftReason(_ origin: MemoraDocument.DraftOrigin) -> String {
    let shape = origin.modelTitle.map { "形は、前の「\($0)」に合わせました。" } ?? ""
    return "「\(origin.taskTitle)」のために、\(origin.meetingTitle)から作った下書きです。\(shape)（要確認）の所は、直してから使ってください。"
  }

  private func caption(_ document: MemoraDocument) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E) H:mm"
    var parts = ["\(formatter.string(from: document.updatedAt)) に作成"]
    if let spaceID = document.spaceID, let space = model.space(id: spaceID) {
      parts.append(space.name)
    }
    return parts.joined(separator: " · ")
  }

  private enum ShareFormat {
    case pdf
    case word
    case powerPoint
    case text
  }

  private func share(_ document: MemoraDocument, as format: ShareFormat) {
    if format == .pdf {
      let workspace = model.currentTeamID, generation = model.aiWorkspaceGeneration
      pdfExport.start(document: document, isCurrent: {
        model.currentTeamID == workspace && model.aiWorkspaceGeneration == generation
          && !model.isRestoring && !model.isStoreProtected && model.document(id: document.id) == document
      }, completed: { url in
        shareItems = [url]
        isSharing = true
      }, failed: { exportErrorMessage = $0 })
      return
    }
    do {
      switch format {
      case .word:
        shareItems = [try originalArtifact(document, suffix: "docx") ?? DOCXWriter.write(document)]
      case .pdf:
        return
      case .powerPoint:
        if document.companyTemplateID == nil && !document.slides.isEmpty {
          // Stored standard exports may predate the current pagination policy.
          shareItems = [try PPTXWriter.write(document)]
        } else {
          shareItems = [try originalArtifact(document, suffix: "pptx") ?? PPTXWriter.write(document)]
        }
      case .text:
        shareItems = [document.plainText]
      }
      isSharing = true
    } catch let error as CocoaError where error.code == .fileNoSuchFile && document.companyTemplateID != nil {
      exportErrorMessage = "会社書式のファイルが見つかりません。共有メニューからテキストで共有できます。"
    } catch {
      exportErrorMessage = error.memoraUserMessage
    }
  }

  private func originalArtifact(_ document: MemoraDocument, suffix: String) throws -> URL? {
    if document.hasOutdatedArtifact && document.companyTemplateID == nil { return nil }
    if document.companyTemplateID != nil {
      guard document.artifactFormat?.lowercased() == suffix, let name = document.artifactFileReference,
            let source = ProjectSourceFiles.resolve(name) else { throw CocoaError(.fileNoSuchFile) }
      return try ArtifactExportFile.copy(source, preferredName: document.exportFileName, suffix: suffix)
    }
    guard document.artifactFormat?.lowercased() == suffix, let name = document.artifactFileReference,
          let source = ProjectSourceFiles.resolve(name) else { return nil }
    return try ArtifactExportFile.copy(source, preferredName: document.exportFileName, suffix: suffix)
  }

  private func revisionURL(_ revision: DocumentArtifactRevision) throws -> URL {
    guard model.document(id: documentID)?.artifactHistory?.contains(revision) == true, revision.isValid,
          let url = ProjectSourceFiles.resolve(revision.fileReference),
          let attributes = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
          attributes.isRegularFile == true, attributes.isSymbolicLink != true else { throw CocoaError(.fileNoSuchFile) }
    return url
  }

  private func previewRevision(_ revision: DocumentArtifactRevision) {
    do { artifactPreview = try revisionURL(revision) }
    catch { exportErrorMessage = "以前のファイルが見つかりません。バックアップを確認してください。" }
  }

  private func shareRevision(_ revision: DocumentArtifactRevision) {
    do {
      let source = try revisionURL(revision)
      let name = (model.document(id: documentID)?.exportFileName ?? "成果物") + "-v\(revision.contentRevision)"
      shareItems = [try ArtifactExportFile.copy(source, preferredName: name, suffix: revision.format.rawValue.lowercased())]
      isSharing = true
    } catch { exportErrorMessage = error.memoraUserMessage }
  }

  /// Removes the temporary export once the share sheet is done with it.
  private func cleanUpShare() {
    ArtifactExportFile.removeTemporary(shareItems)
    shareItems = []
  }
}
