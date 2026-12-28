import SwiftUI
import QuickLook

struct ProjectSourceDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var sourceID: UUID
  var initialExcerpt: String? = nil
  var isSheetRoot = false
  @State private var previewURL: URL?
  @State private var isDeleting = false
  @State private var isEditing = false
  @State private var isEditingPrivacy = false
  @State private var isAsking = false
  @State private var isAddingVideoTranscript = false
  @State private var isAttachingSources = false
  @State private var isChoosingSummaryOptions = false
  @State private var isChoosingWorkspaceMembership = false
  @State private var sourceActionFailure: String?
  @State private var partitionRequest: PDFSourcePartitionRequest?
  @State private var showsOriginal = false
  @State private var showsSummary = false
  @State private var textLoader = ProjectSourceTextLoader()
  @State private var textRetry = 0
  @State private var hidesFilingSuggestions = false
  @State private var selectedReadingTab = 0
  @Namespace private var attachmentZoom

  var body: some View {
    Group {
    if let source = model.source(id: sourceID) {
      let snapshot = textLoader.snapshot
      let extracted = snapshot.value(for: sourceID) ?? []
      let request = ProjectSourceTextRequest(sourceID: sourceID, reference: source.extractedTextReference, retry: textRetry)
      let cannotChange = isPreparing(source) || model.isRestoring || model.isStoreProtected
      let previousSummaries = self.previousSummaries(for: source)
      let revisions = source.revisions ?? []
      let availabilityMessage = source.processingStatus == .ready || source.kind == .youtube ? nonempty(source.availabilityNotice) : nil
      let summaryFailureText = summaryFailure(for: source)
      let hasSummaryDetails = nonempty(source.summary) != nil || summaryFailureText != nil || !previousSummaries.isEmpty
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 20) {
            header(source)
            if let sourceActionFailure { Text(sourceActionFailure).font(.footnote).foregroundStyle(.secondary) }
            if !hidesFilingSuggestions {
              let filing = model.sourceFilingSuggestions(for: sourceID)
              if !filing.isEmpty {
                filingCard(source: source, suggestions: filing)
              }
            }
            if let page = source.resumePage, source.kind == .pdf {
              Button("ページ\(page)から読み取りを続ける", icon: .arrowClockwise) {
                model.resumeProjectSource(sourceID)
              }.frame(minHeight: 44).disabled(cannotChange)
            } else if source.kind == .pdf, !(source.ocrFailedPages ?? []).isEmpty, source.canProvideText {
              Button("画像内の文字を再読み取り", icon: .arrowClockwise) {
                model.resumeProjectSource(sourceID)
              }.frame(minHeight: 44).disabled(cannotChange)
            }
            if source.kind == .youtube, !source.canProvideText {
              Text("字幕がまだありません。お持ちの動画・字幕ファイルの追加や、権限のあるYouTubeアカウントとの接続を試せます。")
                .font(.subheadline).foregroundStyle(.secondary)
              Button("動画・字幕ファイルを追加", icon: .paperclip) {
                guard canStartSourceChange() else { return }
                isAddingVideoTranscript = true
              }
                .frame(minHeight: 44).disabled(cannotChange)
              if let id = source.metadata?["videoTranscriptMeetingID"].flatMap(UUID.init(uuidString:)), model.meeting(id: id) != nil {
                NavigationLink("以前の字幕・要約を開く", value: LibraryRoute.meeting(id)).frame(minHeight: 44)
              }
            }
            if source.processingStatus == .failed || source.processingStatus == .unavailable,
               source.kind != .youtube, source.resumePage == nil {
              Text(nonempty(source.errorInformation) ?? "内容を読み取れませんでした。元の資料を確認するか、もう一度お試しください。")
                .font(.footnote).foregroundStyle(.secondary)
              Button("もう一度試す", icon: .arrowClockwise) {
                guard canStartSourceChange() else { return }
                if source.kind == .pdf, source.localFileReference != nil {
                  _ = model.rereadProjectPDFSource(sourceID)
                } else if source.originalURL != nil, source.kind == .web || source.kind == .pdf {
                  Task { await model.acquireRemoteSource(sourceID, refresh: true) }
                } else {
                  Task { await model.prepareProjectSource(sourceID) }
                }
              }.frame(minHeight: 44).disabled(cannotChange)
            }
            if source.kind == .note, !model.attachedSources(of: source).isEmpty {
              attachedSourcesSection(source)
            }
            MemoraSectionPicker(
              items: [0, 1, 2],
              selection: $selectedReadingTab,
              title: { $0 == 0 ? "要約" : $0 == 1 ? "本文" : "元のファイル" },
              compact: true
            )
            .memoraEnter()
            if selectedReadingTab == 0 {
              summarySection(source: source, failure: summaryFailureText,
                             previousSummaries: previousSummaries, cannotChange: cannotChange,
                             hasSummaryDetails: hasSummaryDetails)
            } else if selectedReadingTab == 1 {
              originalContent(source: source, extracted: extracted, snapshot: snapshot)
            } else {
              fileContent(source: source)
            }
            usedBySection(source)
            if source.canProvideText {
              Button("この資料について聞く", icon: .questionmarkBubble) { isAsking = true }
                .buttonStyle(.plain).font(.subheadline)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
                .accessibilityIdentifier("source.askAI")
            }
            if availabilityMessage != nil || !revisions.isEmpty {
              VStack(alignment: .leading, spacing: 12) {
                Divider()
                if let availabilityMessage {
                  DisclosureGroup("資料について") { Text(availabilityMessage).font(.footnote).foregroundStyle(.secondary) }
                }
                if !revisions.isEmpty {
                  DisclosureGroup("原文の更新履歴") {
                    ForEach(Array(revisions.enumerated()), id: \.offset) { _, revision in
                      VStack(alignment: .leading, spacing: 8) {
                        Text(revision.acquiredAt.formatted(date: .abbreviated, time: .shortened)).font(MemoraTypography.metadata).foregroundStyle(.secondary)
                        if let summary = nonempty(revision.summary) { MarkdownDocumentView(markdown: summary, isLazy: true) }
                      }
                    }
                  }
                }
              }
              .font(.subheadline).tint(MemoraPalette.textSecondary)
            }
          }
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .padding(ProjectLayout.horizontalInset)
          .frame(maxWidth: .infinity, alignment: .center)
        }
        .memoraReadingAppear()
        .onChange(of: extracted) { _, blocks in
          guard let initialExcerpt, let index = blocks.firstIndex(where: { $0.text.contains(initialExcerpt) }) else { return }
          showsOriginal = true
          // The disclosure's header already exists before its text is expanded.
          proxy.scrollTo("source.original", anchor: .top)
          if showsOriginal { proxy.scrollTo("source.text.\(index)", anchor: .top) }
        }
        .onChange(of: showsOriginal) { _, expanded in
          guard expanded, let initialExcerpt,
                let index = extracted.firstIndex(where: { $0.text.contains(initialExcerpt) }) else { return }
          proxy.scrollTo("source.text.\(index)", anchor: .top)
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle(source.kind == .note ? "資料" : "資料").navigationBarTitleDisplayMode(.inline)
      .memoraBackButton(!isSheetRoot)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false) {
          ShareLink(item: shareText(for: source)) {
            ToolbarActionLabel("共有", icon: .squareAndArrowUp)
          }
        }
        ToolbarMenuActionItem {
          Menu {
            if source.kind == .note {
              Button("メモを編集", icon: .pencil) { isEditing = true }.disabled(extracted.isEmpty)
              Button("資料を添付", icon: .paperclip) { isAttachingSources = true }
            }
            if source.canProvideText {
              Button(nonempty(source.summary) == nil ? "要約を作成" : "要約を作り直す", icon: .sparkles) {
                guard canStartSourceChange() else { return }
                Task { await model.summarizeProjectSource(sourceID, retry: true) }
              }
              Button("要約の設定", icon: .sliderHorizontal3) {
                guard canStartSourceChange() else { return }
                isChoosingSummaryOptions = true
              }
            }
            if source.originalURL != nil, source.kind == .web || source.kind == .pdf {
              Button("原文を更新", icon: .arrowClockwise) {
                guard canStartSourceChange() else { return }
                Task { await model.acquireRemoteSource(sourceID, refresh: true) }
              }
            }
            if source.kind == .pdf, source.localFileReference != nil {
              Button("原文を読み直す", icon: .arrowClockwise) {
                guard canStartSourceChange() else { return }
                sourceActionFailure = nil
                if !model.rereadProjectPDFSource(sourceID) {
                  sourceActionFailure = "原文を読み直せませんでした。保存したPDFと保存先を確認して、もう一度お試しください。"
                }
              }
              Button("PDFを分けて追加", icon: .docText) {
                guard canStartSourceChange(), let current = model.source(id: sourceID), current.kind == .pdf,
                      let reference = current.localFileReference, let file = ProjectSourceFiles.resolve(reference),
                      let context = LocalImportContext(projectID: current.projectID, in: model) else { return }
                partitionRequest = PDFSourcePartitionRequest(url: file, context: context, originalSource: current)
              }
            }
            if model.currentTeamID == nil {
              Button("ワークスペースに追加", icon: .folderBadgePlus) { isChoosingWorkspaceMembership = true }
            }
            Button("プライバシー", icon: .lock) { isEditingPrivacy = true }
            Button("資料を削除", icon: .trash, role: .destructive) { isDeleting = true }
          } label: { ToolbarMenuGlyph("その他", icon: .ellipsis) }
          .disabled(cannotChange)
        }
      }
      .quickLookPreview($previewURL)
      .task(id: sourceID) {
        if model.source(id: sourceID)?.processingStatus == .pending { await model.prepareProjectSource(sourceID) }
      }
      .task(id: request) {
        await textLoader.load(request) { model.source(id: sourceID)?.extractedTextReference == request.reference }
        if initialExcerpt != nil { showsOriginal = true }
      }
      .sheet(isPresented: $isAddingVideoTranscript) { VideoTranscriptImportSheet(source: source) { _ in } }
      .sheet(isPresented: $isAttachingSources) { ProjectNoteAttachSheet(noteID: sourceID) }
      .sheet(isPresented: $isChoosingSummaryOptions) { SourceSummaryOptionsSheet(sourceID: sourceID) }
      .sheet(item: $partitionRequest) { request in PDFSourcePartitionSheet(request: request) }
      .sheet(isPresented: $isAsking) { AIQuestionView(request: AIQuestionRequest(question: "", scope: .global, sourceID: sourceID)) }
      .sheet(isPresented: $isEditing) { ProjectNoteEditSheet(source: source, text: extracted.map(\.text).joined(separator: "\n")) }
      .sheet(isPresented: $isEditingPrivacy) { ProjectSourcePrivacySheet(source: source) }
      .sheet(isPresented: $isChoosingWorkspaceMembership) { ProjectSourceMembershipSheet(sourceID: sourceID) }
      .confirmationDialog("資料を削除しますか？", isPresented: $isDeleting, titleVisibility: .visible) {
        Button("削除", role: .destructive) { if model.deleteProjectSource(sourceID) { dismiss() } }
        Button("やめる", role: .cancel) {}
      } message: { Text("保存したコピーと要約を削除します。元のファイルや他の記録は削除しません。") }
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
    } else { MemoraEmptyState(illustration: .search, title: "資料が見つかりません") }
    }
    .memoraScreenEntrance()
  }

  /// A lexical hint, not a classification. The person taps a folder; nothing
  /// is moved automatically, and an unfiled source becomes filed only then.
  private func filingCard(source: ProjectSource, suggestions: [SourceFilingSuggestion]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack(alignment: .firstTextBaseline) {
        Label("この資料の置き場所", icon: .folder)
          .font(MemoraTypography.rowTitle)
        Spacer(minLength: 8)
        Button("あとで") {
          hidesFilingSuggestions = true
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      }
      ForEach(suggestions) { suggestion in
        Button {
          let succeeded = source.projectID == nil
            ? model.moveProjectSource(sourceID, to: suggestion.folderID)
            : model.linkProjectSource(sourceID, to: suggestion.folderID)
          if succeeded {
            hidesFilingSuggestions = true
            InteractionFeedback.shared.send(.success)
          } else {
            sourceActionFailure = "フォルダに追加できませんでした。"
          }
        } label: {
          HStack(alignment: .top, spacing: MemoraSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
              Text(model.folderLocationName(suggestion.folderID))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("共通する語：\(suggestion.reason)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(icon: .plus, size: 13)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(model.folderLocationName(suggestion.folderID))に追加")
        .accessibilityHint("この資料をそのフォルダに追加します")
      }
      Text("自動では移動しません。選んだときだけ追加します。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
  }

  private func header(_ source: ProjectSource) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(source.title)
        .memoraDrawingTitle()
        .foregroundStyle(MemoraPalette.textPrimary)
        .textSelection(.enabled)
        .memoraTitleReveal()
        .accessibilityAddTraits(.isHeader)
      HStack(alignment: .center, spacing: MemoraSpacing.xs) {
        ProjectSourceThumbnail(source: source, size: 14, iconSize: 14)
        Text(metadataDescription(for: source))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let folder = sourceFolderName(source) {
        HStack(alignment: .center, spacing: MemoraSpacing.xs) {
          Image(icon: .folder, size: 14)
            .foregroundStyle(MemoraPalette.textSecondary)
            .accessibilityHidden(true)
          Text(folder)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      if source.kind != .note, let state = acquisitionState(for: source) {
        Text(state)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraEnter()
  }

  private func sourceFolderName(_ source: ProjectSource) -> String? {
    if let id = source.projectID, let space = model.space(id: id) { return space.name }
    if let id = source.additionalProjectIDs?.first, let space = model.space(id: id) { return space.name }
    return nil
  }

  private func shareText(for source: ProjectSource) -> String {
    if let url = source.originalURL { return url.absoluteString }
    if let summary = nonempty(source.summary) { return summary }
    return source.title
  }

  private func usedBySection(_ source: ProjectSource) -> some View {
    let documents = model.documents.filter { document in
      (document.sourceProjectFileIDs ?? []).contains(sourceID)
        || document.provenance?.projectSources.contains(where: { $0.id == sourceID }) == true
    }
    return Group {
      if !documents.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
            Text("使われている所")
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            Text("\(documents.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            Spacer(minLength: 0)
          }
          VStack(spacing: 0) {
            ForEach(Array(documents.enumerated()), id: \.element.id) { index, document in
              NavigationLink(value: LibraryRoute.document(document.id)) {
                HStack(spacing: MemoraSpacing.md) {
                  VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                    Text(document.displayTitle)
                      .font(MemoraTypography.rowTitle)
                      .foregroundStyle(MemoraPalette.textPrimary)
                    Text("\(document.kind == .slides ? "スライド" : "成果物") · \(Self.shortDay(document.updatedAt))")
                      .font(MemoraTypography.metadata)
                      .foregroundStyle(MemoraPalette.textSecondary)
                  }
                  Spacer(minLength: 0)
                  MemoraDisclosureArrow()
                }
                .padding(.vertical, MemoraSpacing.md)
                .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
                .contentShape(Rectangle())
              }
              .buttonStyle(MemoraRowButtonStyle())
              .navigationLinkIndicatorVisibility(.hidden)
              if index < documents.count - 1 { MemoraRowDivider() }
            }
          }
        }
        .memoraEnter()
      }
    }
  }

  private static func shortDay(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E)"
    return formatter.string(from: date)
  }

  @ViewBuilder
  private func originalContent(source: ProjectSource, extracted: [ProjectSourceText],
                               snapshot: MemoraLoadSnapshot<UUID, [ProjectSourceText]>) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if let url = source.originalURL { Link("元のページを開く", destination: url).frame(minHeight: 44) }
      if source.canProvideText || !extracted.isEmpty {
        MemoraLoadingContainer(state: snapshot.state(for: sourceID), label: "読み込んでいます…",
          activityID: snapshot.activityID, failure: snapshot.key == sourceID ? snapshot.failure : nil,
          retry: { textRetry += 1 }, cancel: { textLoader.stop() }) {
            LazyVStack(alignment: .leading, spacing: 20) {
              ForEach(Array(extracted.enumerated()), id: \.offset) { index, block in
                VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
                  if let page = block.page, source.kind == .pdf {
                    NavigationLink("ページ \(page)", value: LibraryRoute.projectPDF(sourceID, page))
                      .font(.footnote).frame(minHeight: 44)
                  }
                  if let time = ProjectCitationLocation.playbackTime(block.time) {
                    if source.localFileReference != nil {
                      NavigationLink(MemoraFormat.duration(time)) { SourceMediaPlayerView(sourceID: sourceID, start: time) }
                        .font(.footnote).frame(minHeight: 44)
                    } else if let original = source.originalURL, var parts = URLComponents(url: original, resolvingAgainstBaseURL: false) {
                      let _ = parts.queryItems = (parts.queryItems ?? []).filter { $0.name != "t" } + [URLQueryItem(name: "t", value: String(Int(time)))]
                      if let url = parts.url { Link(MemoraFormat.duration(time), destination: url).font(.footnote).frame(minHeight: 44) }
                    }
                  }
                  Text(block.text).memoraReadingText().textSelection(.enabled)
                }.id("source.text.\(index)")
                .memoraEnter()
              }
            }
            .memoraTextReveal()
        }
      } else {
        Text("本文はまだありません。")
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private func fileContent(source: ProjectSource) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if let url = source.originalURL { Link("元のページを開く", destination: url).frame(minHeight: 44) }
      if let name = source.localFileReference, let file = ProjectSourceFiles.resolve(name) {
        if source.kind == .pdf {
          NavigationLink("PDFを開く", value: LibraryRoute.projectPDF(sourceID, 1)).frame(minHeight: 44)
        } else if source.kind == .audio || source.kind == .video || source.kind == .youtube {
          NavigationLink("再生") { SourceMediaPlayerView(sourceID: sourceID) }.frame(minHeight: 44)
        } else {
          Button { previewURL = file } label: {
            HStack(spacing: MemoraSpacing.sm) {
              MemoraFileIcon(kind: source.fileKind ?? MemoraFileKind(fileExtension: file.pathExtension) ?? .text, size: 20)
              Text("元のファイルを開く")
            }
            .frame(minHeight: 44)
          }
        }
      }
      if let resume = source.resumePage, source.kind == .pdf {
        Button("ページ\(resume)から読み取りを続ける", icon: .arrowClockwise) {
          model.resumeProjectSource(sourceID)
        }.frame(minHeight: 44)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func summarySection(source: ProjectSource, failure: String?, previousSummaries: [String],
                              cannotChange: Bool, hasSummaryDetails: Bool) -> some View {
    Group {
      VStack(alignment: .leading, spacing: MemoraSpacing.md) {
        if nonempty(source.summary) != nil {
          Text("要点")
            .font(MemoraTypography.sectionHeading)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityAddTraits(.isHeader)
        }
        if let summary = nonempty(source.summary) {
          if source.summaryTextReference != source.extractedTextReference {
            Text("以前の原文から作成した要約です").font(MemoraTypography.metadata).foregroundStyle(.secondary)
          }
          MarkdownDocumentView(markdown: summary, isLazy: true, hidesDocumentTitle: true)
            .memoraTextReveal()
        }
        if let failure {
          VStack(alignment: .leading, spacing: 8) {
            Text(failure).font(.footnote).foregroundStyle(.secondary)
            if source.canProvideText {
              Button("もう一度要約する", icon: .arrowClockwise) {
                guard canStartSourceChange() else { return }
                Task { await model.summarizeProjectSource(sourceID, retry: true) }
              }.frame(minHeight: 44).disabled(cannotChange)
            }
          }
        }
        if !previousSummaries.isEmpty {
          DisclosureGroup("以前の要約") {
            ForEach(Array(previousSummaries.enumerated()), id: \.offset) { index, summary in
              DisclosureGroup("保存済みの要約 \(index + 1)") {
                MarkdownDocumentView(markdown: summary, isLazy: true)
              }
            }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func isPreparing(_ source: ProjectSource) -> Bool {
    model.projectSourceProcessingIDs.contains(sourceID) ||
      source.processingStatus == .pending || source.processingStatus == .processing || source.summaryStatus == .processing
  }

  private func canStartSourceChange() -> Bool {
    guard let current = model.source(id: sourceID),
          !model.isRestoring, !model.isStoreProtected,
          model.sourcePreparationJobs[sourceID] == nil else { return false }
    return !isPreparing(current)
  }

  private func summaryFailure(for source: ProjectSource) -> String? {
    if let message = nonempty(source.summaryError) { return message }
    guard source.summaryStatus == .failed || source.summaryStatus == .unavailable else { return nil }
    return source.canProvideText
      ? "要約を作成できませんでした。原文は引き続き確認できます。"
      : "要約を作成できませんでした。資料の内容を取得してから、もう一度お試しください。"
  }

  private func attachedSourcesSection(_ source: ProjectSource) -> some View {
    let attachments = model.attachedSources(of: source)
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("添付資料").font(MemoraTypography.sectionHeading)
      Text("添付資料はそれぞれ独立して検索・引用されます。").font(MemoraTypography.metadata).foregroundStyle(.secondary)
      ForEach(Array(attachments.enumerated()), id: \.element.id) { index, attachment in
        HStack(spacing: 8) {
          NavigationLink {
            if reduceMotion {
              ProjectSourceDetailView(sourceID: attachment.id)
            } else {
              ProjectSourceDetailView(sourceID: attachment.id)
                .navigationTransition(.zoom(sourceID: attachment.id, in: attachmentZoom))
            }
          } label: {
            ProjectSourceRow(source: attachment)
              .matchedTransitionSource(id: attachment.id, in: attachmentZoom)
          }
          .buttonStyle(.plain)
          Menu {
            Button("上へ移動", icon: .arrowUp) {
              moveAttachment(attachment.id, index: index, by: -1)
            }.disabled(index == 0)
            Button("下へ移動", icon: .arrowDown) {
              moveAttachment(attachment.id, index: index, by: 1)
            }.disabled(index == attachments.count - 1)
            Divider()
            Button("添付を解除", icon: .xmark, role: .destructive) {
              if !model.removeAttachedSource(attachment.id, fromNote: source.id) {
                sourceActionFailure = "添付を解除できませんでした。空き容量を確認してください。"
              }
            }
          } label: {
            Image(icon: .ellipsis, size: MemoraIconMetrics.accessory)
              .frame(width: 44, height: 44)
              .contentShape(Rectangle())
          }
          .accessibilityLabel("添付の操作")
        }
      }
    }
  }

  private func moveAttachment(_ id: UUID, index: Int, by offset: Int) {
    if !model.moveAttachedSource(id, inNote: sourceID, offset: offset) {
      sourceActionFailure = "添付資料の順序を変更できませんでした。空き容量を確認してください。"
    }
  }

  private func previousSummaries(for source: ProjectSource) -> [String] {
    // Original revisions already retain their own summaries; don't show those twice.
    var seen = Set(([source.summary] + (source.revisions ?? []).map(\.summary)).compactMap(nonempty))
    return Array((source.summaryHistory ?? []).reversed().compactMap { value in
      guard let summary = nonempty(value), seen.insert(summary).inserted else { return nil }
      return summary
    }.prefix(3))
  }

  private func nonempty(_ value: String?) -> String? {
    guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    return value
  }

  private func originalLabel(for source: ProjectSource) -> String {
    if source.kind == .note { return "ノート本文" }
    if source.kind == .audio || source.kind == .video || source.kind == .youtube { return "文字起こし・字幕" }
    return "原文"
  }

  private func acquisitionState(for source: ProjectSource) -> String? {
    switch source.processingStatus {
    case .pending, .processing:
      return "取得中"
    case .failed, .unavailable:
      return metadataOnlyState(for: source) ?? "内容未取得"
    case .ready:
      guard source.canProvideText else {
        return metadataOnlyState(for: source) ?? "内容未取得"
      }
      return source.textCoverage == .partial ? "一部の内容" : nil
    }
  }

  private func metadataOnlyState(for source: ProjectSource) -> String? {
    if hasYouTubeMetadata(source) { return "メタデータのみ" }
    if hasFetchedWebMetadata(source) { return "タイトルとURLのみ" }
    return nil
  }

  private func hasYouTubeMetadata(_ source: ProjectSource) -> Bool {
    source.kind == .youtube && nonempty(source.metadata?["youtubeTitle"]) != nil
  }

  private func hasFetchedWebMetadata(_ source: ProjectSource) -> Bool {
    source.kind == .web && !source.canProvideText && nonempty(source.metadata?["webFetchedAt"]) != nil
  }

  private func metadataDescription(for source: ProjectSource) -> String {
    var parts = [source.kindLabel]
    if let pageCount = source.pageCount, pageCount > 0, source.kind == .pdf {
      parts.append("\(pageCount)ページ")
    } else if let host = source.originalURL?.host, !host.isEmpty {
      parts.append(host.hasPrefix("www.") ? String(host.dropFirst(4)) : host)
    }
    let date = source.acquiredAt ?? source.webFetchedAt ?? source.createdAt
    parts.append(Self.shortDay(date) + " に追加")
    return parts.joined(separator: " · ")
  }
}
