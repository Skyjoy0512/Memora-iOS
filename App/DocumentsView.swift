import SwiftUI

/// Every document and slide deck, newest first. Opened from the side menu.
struct DocumentsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var pendingDeletion: MemoraDocument?
  @State private var createdPage: MemoraDocument?
  @State private var isEmptyWeekNoticePresented = false
  @State private var operationError: String?
  @State private var query = ""
  @State private var isSearching = false
  @State private var kindFilter = Filter.all
  @State private var editingDraft: MailDraft?
  private var isSidebarRoot: Bool { model.selectedTab == .library && model.libraryPath == [.documents] }
  private var canCreatePage: Bool { model.currentTeamID == nil && !model.isStoreProtected }

  enum Filter: String, CaseIterable, Identifiable {
    case all, document, slides, mail, company
    var id: Self { self }
    var title: String {
      switch self {
      case .all: "すべて"
      case .document: "文書"
      case .slides: "スライド"
      case .mail: "メール"
      case .company: "会社の書式"
      }
    }
  }

  var body: some View {
    let isAwaitingQuery = isSearching && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let documents = isAwaitingQuery ? [] : model.documents.filter { document in
      matchesFilter(document)
        && CollectionSearch.matches(query, fields: [document.displayTitle, document.markdown,
          document.spaceID.flatMap { model.space(id: $0)?.name } ?? "",
          document.weekStart == nil ? document.kind.label : "週報"]
          + document.slides.flatMap { [$0.title, $0.notes] + $0.bullets })
    }
    let drafts = isAwaitingQuery || !matchesMailFilter ? [] : model.mailDrafts
      .filter { $0.workspaceID == model.currentTeamID && $0.status == .draft }
      .filter { CollectionSearch.matches(query, fields: [$0.subject, $0.body, $0.recipients.joined(separator: " ")]) }
      .sorted { $0.updatedAt > $1.updatedAt }
    let total = documents.count + drafts.count

    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        MemoraSectionPicker(items: Filter.allCases, selection: $kindFilter, title: \.title,
                            compact: true, horizontalPadding: MemoraSpacing.screen)
          .memoraChipPop(isOn: kindFilter != .all)
          .padding(.top, MemoraSpacing.sm)
          .padding(.bottom, MemoraSpacing.md)
          .memoraEnter()
        if total == 0 && !isAwaitingQuery {
          if isSearching {
            CollectionSearchState(title: "見つかりません",
              message: "タイトルや本文の一部で検索してください。",
              clear: { query = "" })
              .accessibilityIdentifier("documents.search.state")
          } else if model.documents.isEmpty && kindFilter == .all {
            MemoraEmptyState(illustration: .sources, title: "成果物はまだありません",
              message: "AIに頼むと、記録から文書やスライドを作れます。",
              actionTitle: "AIで作る", actionIcon: .sparkles) { model.openSystemDestination(.askAI) }
              .padding(.top, MemoraSpacing.section)
          } else if isSearching {
            CollectionSearchState(title: "成果物を検索",
              message: "タイトル・本文・フォルダ名から探せます。")
          } else {
            MemoraEmptyState(illustration: .sources, title: "この種類の成果物はありません",
              message: "別の種類を選ぶか、新しく作ってください。")
              .padding(.top, MemoraSpacing.section)
          }
        } else if isAwaitingQuery {
          CollectionSearchState(title: "成果物を検索",
            message: "タイトル・本文・フォルダ名から探せます。")
            .accessibilityIdentifier("documents.search.state")
        } else {
          ForEach(Array(documents.enumerated()), id: \.element.id) { index, document in
            NavigationLink(value: LibraryRoute.document(document.id)) {
              documentRow(document)
            }
            .buttonStyle(MemoraRowButtonStyle())
            .navigationLinkIndicatorVisibility(.hidden)
            .contextMenu {
              Button("削除", icon: .trash, role: .destructive) { pendingDeletion = document }
            }
            .memoraEnter()
            if index < documents.count - 1 || !drafts.isEmpty {
              MemoraRowDivider().padding(.horizontal, MemoraSpacing.screen)
            }
          }
          ForEach(Array(drafts.enumerated()), id: \.element.id) { index, draft in
            Button {
              InteractionFeedback.shared.send(.tap)
              editingDraft = draft
            } label: {
              mailRow(draft)
            }
            .buttonStyle(MemoraRowButtonStyle())
            .contextMenu {
              Button("削除", icon: .trash, role: .destructive) { _ = model.deleteMailDraft(draft.id) }
            }
            .memoraEnter()
            if index < drafts.count - 1 {
              MemoraRowDivider().padding(.horizontal, MemoraSpacing.screen)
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
    .memoraScreenEntrance()
    .navigationTitle("成果物")
    .memoraBackButton()
    .accessibilityAddTraits(.isHeader)
    .navigationBarTitleDisplayMode(.inline)
    .toolbarSearch(text: $query, isPresented: $isSearching, prompt: "タイトル・本文を検索")
    .toolbar {
      ToolbarActionItem {
        ToolbarIconButton("成果物を検索", icon: .magnifyingglass) { isSearching = true }
      }
      ToolbarActionGap()
      ToolbarActionItem(usesSystemBackground: true) {
        Menu {
          if canCreatePage {
            Button("新しいページ", icon: .squareAndPencil) {
              if let page = model.createPage(projectID: nil) {
                createdPage = page
              } else {
                operationError = "ページを作成できませんでした。保存先を確認して、もう一度お試しください。"
              }
            }
          }
          Button("今週の週報を作る", icon: .calendarBadgeCheckmark) {
            switch model.makeWeeklyReview(containing: .now) {
            case .saved(let review):
              model.push(.document(review.id))
            case .noContent:
              isEmptyWeekNoticePresented = true
            case .failed:
              operationError = "週報を保存できませんでした。保存先を確認して、もう一度お試しください。"
            }
          }
          NavigationLink { MailDraftsView() } label: { Label("メール下書き", icon: .envelope) }
          NavigationLink { CompanyTemplatesView() } label: { Label("会社テンプレート", icon: .docOnDoc) }
        } label: { ToolbarIconGlyph(icon: .plus) }
        .accessibilityLabel("新しく作る")
      }
    }
    .sheet(item: $createdPage) { page in
      DocumentEditSheet(document: page)
    }
    .sheet(item: $editingDraft) { draft in
      MailDraftSheet(draft: draft) { editingDraft = nil }
    }
    .onChange(of: model.sidebarSearchRequest) { _, request in
      if request != nil && isSidebarRoot && !model.isToolsPresented { isSearching = true }
    }
    .alert("今週はまだ記録がありません", isPresented: $isEmptyWeekNoticePresented) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("会議やジャーナルの記録、完了したタスクがあると、週報を作れます。")
    }
    .confirmationDialog(
      "「\(pendingDeletion?.displayTitle ?? "")」を削除しますか？",
      isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
      titleVisibility: .visible
    ) {
      Button("削除", role: .destructive) {
        if let document = pendingDeletion {
          if !model.deleteDocument(document.id) {
            operationError = "「\(document.displayTitle)」を削除できませんでした。成果物は残っています。もう一度お試しください。"
          }
        }
        pendingDeletion = nil
      }
      Button("やめる", role: .cancel) { pendingDeletion = nil }
    } message: {
      Text(pendingDeletion?.artifactHistory?.isEmpty == false
        ? "以前のファイルも削除され、元に戻せません。会社テンプレートの元のファイルは残ります。"
        : "削除した成果物は元に戻せません。")
    }
    .alert("操作を完了できませんでした", isPresented: Binding(get: { operationError != nil }, set: { if !$0 { operationError = nil } })) {
      Button("閉じる", role: .cancel) { operationError = nil }
    } message: { Text(operationError ?? "") }
  }

  private var matchesMailFilter: Bool { kindFilter == .all || kindFilter == .mail }

  private func matchesFilter(_ document: MemoraDocument) -> Bool {
    switch kindFilter {
    case .all: true
    case .document: document.kind == .document && document.companyTemplateID == nil
    case .slides: document.kind == .slides
    case .mail: false
    case .company: document.companyTemplateID != nil
    }
  }

  private func documentRow(_ document: MemoraDocument) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      documentThumbnail(document)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(document.displayTitle)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
        Text(documentMeta(document))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      MemoraDisclosureArrow()
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: 68, alignment: .leading)
    .contentShape(Rectangle())
  }

  @ViewBuilder
  private func documentThumbnail(_ document: MemoraDocument) -> some View {
    if let ref = document.artifactFileReference,
       ["docx", "pptx"].contains(where: { document.artifactFormat?.lowercased() == $0 }) {
      MemoraFileIcon(fileReference: ref, fallback: document.kind.symbol, size: 28)
        .frame(width: 76, height: 43)
    } else if document.kind == .slides, let page = SlidePageLayout.pages(for: document).first {
      SlideView(page: page)
        .frame(width: 76, height: 43)
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
        .allowsHitTesting(false)
    } else {
      MemoraDrawnTemplateThumb(width: 43)
        .frame(width: 76, height: 43)
    }
  }

  private func documentMeta(_ document: MemoraDocument) -> String {
    let calendar = Calendar.current
    let day: String
    if calendar.isDateInToday(document.updatedAt) {
      day = "今日 \(MemoraFormat.meetingTime(document.updatedAt))"
    } else if calendar.isDateInYesterday(document.updatedAt) {
      day = "昨日"
    } else {
      day = Self.dayFormatter.string(from: document.updatedAt)
    }
    var parts: [String] = []
    if document.kind == .slides {
      parts.append("スライド \(document.slides.count)枚")
    } else {
      parts.append(document.isPage == true ? "ページ" : "文書")
    }
    parts.append(day)
    if let spaceID = document.spaceID, let space = model.space(id: spaceID) {
      parts.append(space.name)
    }
    return parts.joined(separator: " · ")
  }

  private func mailRow(_ draft: MailDraft) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      Image(icon: .envelope, size: 26)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 44, height: 44)
        .background(MemoraPalette.selection,
                    in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(draft.subject.isEmpty ? "件名なし" : draft.subject)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Text("メールの下書き · \(Self.dayFormatter.string(from: draft.updatedAt))")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      MemoraDisclosureArrow()
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: 68, alignment: .leading)
    .contentShape(Rectangle())
  }

  private static let dayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d"
    return formatter
  }()
}
