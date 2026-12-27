import SwiftUI

struct PresentationEditorView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var document: MemoraDocument
  @State private var slidePath: [UUID]
  @State private var selectedSlideID: UUID?
  @State private var didLoadDraft = false
  @State private var isDraftReady = false
  @State private var draft: MemoraDocument
  @State private var failure: String?
  @State private var confirmsDiscard = false

  init(document: MemoraDocument, initialSlideID: UUID? = nil) {
    _slidePath = State(initialValue: initialSlideID.map { [$0] } ?? [])
    _selectedSlideID = State(initialValue: initialSlideID ?? document.slides.first?.id)
    self.document = document
    _draft = State(initialValue: document)
  }

  private var selectedIndex: Int {
    guard let id = selectedSlideID, let index = draft.slides.firstIndex(where: { $0.id == id }) else { return 0 }
    return index
  }

  var body: some View {
    let pages = SlidePageLayout.pages(for: draft)
    let index = min(selectedIndex, max(0, draft.slides.count - 1))
    NavigationStack(path: $slidePath) {
      ZStack {
        MemoraPalette.background.ignoresSafeArea()
        ScrollView {
          VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
            topBar
            if pages.indices.contains(index), draft.slides.indices.contains(index) {
              SlideView(page: pages[index])
                .frame(maxWidth: .infinity)
                .frame(height: 201)
                .background(MemoraPalette.card,
                            in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))

              thumbnails(pages)
              currentSlideEditor(draft.slides[index])
            } else {
              MemoraEmptyState(illustration: .sources, title: "スライドがありません",
                message: "スライドを追加すると、ここで編集できます。")
            }
          }
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.md)
          .padding(.bottom, MemoraSpacing.xl)
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .frame(maxWidth: .infinity)
        }
      }
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(for: UUID.self) { id in
        if let index = draft.slides.firstIndex(where: { $0.id == id }) {
          PresentationSlideEditor(slide: $draft.slides[index]).disabled(!isDraftReady)
        } else { Text("このスライドは削除されています。") }
      }
      .disabled(!isDraftReady)
      .task {
        guard !didLoadDraft else { return }
        didLoadDraft = true
        do {
          if let json = try DraftStore.readAll([draftKey])[draftKey] {
            guard let data = json.data(using: .utf8),
                  let restored = try? JSONDecoder().decode(MemoraDocument.self, from: data),
                  restored.id == document.id, restored.updatedAt == document.updatedAt else {
              throw DraftStore.Failure.unreadable
            }
            draft = restored
          }
          if selectedSlideID == nil { selectedSlideID = draft.slides.first?.id }
          isDraftReady = true
        } catch { failure = error.localizedDescription }
      }
      .onChange(of: draft) { _, value in
        if isDraftReady, let data = try? JSONEncoder().encode(value), let json = String(data: data, encoding: .utf8) {
          DraftStore.save(json, key: draftKey)
        }
      }
      .confirmationDialog("変更は下書きに残して閉じますか？", isPresented: $confirmsDiscard, titleVisibility: .visible) {
        Button("下書きを残して閉じる") { dismiss() }
        Button("下書きを破棄", role: .destructive) { DraftStore.clear(draftKey); dismiss() }
      }
      .alert("保存できませんでした", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
        Button("閉じる", role: .cancel) {}
      } message: { Text(failure ?? "") }
    }
  }

  private var topBar: some View {
    HStack(spacing: MemoraSpacing.sm) {
      Button {
        if draft == document { dismiss() } else { confirmsDiscard = true }
      } label: {
        Image(icon: .chevronLeft, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Circle())
          .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("戻る")
      Spacer(minLength: 0)
      Text(draft.title.isEmpty ? "スライド" : draft.title)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 0)
      HStack(spacing: MemoraSpacing.sm) {
        Button {
          InteractionFeedback.shared.send(.tap)
          withAnimation(reduceMotion ? nil : MemoraMotion.control) { draft = document }
        } label: {
          Image(icon: .arrowUturnBackward, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(draft == document)
        .accessibilityLabel("戻す")
        .memoraGlass(in: Circle(), interactive: true, backed: false)
        ShareLink(item: draft.plainText) {
          Image(icon: .squareAndArrowUp, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
        }
        .accessibilityLabel("共有")
        .memoraGlass(in: Circle(), interactive: true, backed: false)
        Menu {
          Button("保存", icon: .checkmark, action: save)
            .disabled(!isDraftReady || draft.slides.isEmpty)
          Button("スライドを追加", icon: .plus) {
            let slide = DocumentSlide(title: "", bullets: [], composition: .init(layout: .b01))
            draft.slides.append(slide)
            selectedSlideID = slide.id
          }
          .disabled(draft.slides.count >= 65)
          if let binding = Binding($draft.presentationPlan) {
            NavigationLink("目的と構成") { PresentationPlanFields(plan: binding, slides: draft.slides) }
          } else {
            Button("目的と構成を整理") {
              draft.presentationPlan = PresentationPlan(storyline: draft.slides.map {
                .init(slideID: $0.id, claim: $0.title.isEmpty ? "主張を入力" : $0.title)
              })
            }
          }
          if document.companyTemplateID == nil {
            NavigationLink("AIで一部を修正") {
              PresentationRevisionView(draft: $draft, original: document)
            }
          }
          if document.companyTemplateID != nil {
            Text("元のファイルと以前のファイルは残ります。")
          }
        } label: {
          Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
        }
        .accessibilityLabel("その他")
        .memoraGlass(in: Circle(), interactive: true, backed: false)
      }
    }
    .memoraEnter()
  }

  private func thumbnails(_ pages: [SlidePage]) -> some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: MemoraSpacing.md) {
        ForEach(Array(draft.slides.enumerated()), id: \.element.id) { index, slide in
          let isSelected = slide.id == draft.slides[min(selectedIndex, max(0, draft.slides.count - 1))].id
          Button {
            InteractionFeedback.shared.send(.selection)
            selectedSlideID = slide.id
          } label: {
            VStack(spacing: MemoraSpacing.xs) {
              if pages.indices.contains(index) {
                SlideView(page: pages[index])
                  .frame(width: 92, height: 52)
                  .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous))
                  .overlay {
                    RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous)
                      .strokeBorder(isSelected ? MemoraPalette.textPrimary : MemoraPalette.border,
                                    lineWidth: isSelected ? 2 : 1)
                  }
              }
              Text("\(index + 1)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(isSelected ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("\(index + 1)枚目、\(slide.title.isEmpty ? "無題のスライド" : slide.title)")
          .accessibilityAddTraits(isSelected ? .isSelected : [])
          .contextMenu {
            Button("前へ", icon: .arrowUp) { moveSlide(slide.id, by: -1) }
              .disabled(index == 0)
            Button("後ろへ", icon: .arrowDown) { moveSlide(slide.id, by: 1) }
              .disabled(index >= draft.slides.count - 1)
            Divider()
            Button("複製", icon: .docOnDoc) { duplicate(slide.id) }
            Button("削除", icon: .trash, role: .destructive) { delete(slide.id) }
          }
          .accessibilityAction(named: Text("前へ")) { moveSlide(slide.id, by: -1) }
          .accessibilityAction(named: Text("後ろへ")) { moveSlide(slide.id, by: 1) }
        }
      }
    }
    .scrollIndicators(.hidden)
    .memoraEnter()
  }

  private func currentSlideEditor(_ slide: DocumentSlide) -> some View {
    let binding = Binding<DocumentSlide>(
      get: {
        draft.slides.first(where: { $0.id == slide.id }) ?? slide
      },
      set: { updated in
        guard let index = draft.slides.firstIndex(where: { $0.id == updated.id }) else { return }
        draft.slides[index] = updated
      }
    )
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("この1枚")
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      VStack(spacing: 0) {
        HStack(spacing: MemoraSpacing.md) {
          Text("題名")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          TextField("題名", text: binding.title)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.trailing)
            .accessibilityLabel("題名")
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
        NavigationLink(value: slide.id) {
          HStack(spacing: MemoraSpacing.md) {
            Text("並べ方")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
            Text(slide.composition?.layout.title ?? "従来のスライド")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
            MemoraDisclosureArrow()
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 52)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .navigationLinkIndicatorVisibility(.hidden)
      }
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("話すこと")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        HStack(alignment: .top, spacing: MemoraSpacing.md) {
          TextField("話すこと", text: binding.notes, axis: .vertical)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(2...5)
            .accessibilityLabel("話すこと")
          Image(icon: .pencil, size: 18)
            .foregroundStyle(MemoraPalette.textSecondary)
            .accessibilityHidden(true)
        }
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .memoraEnter()
  }

  private var draftKey: String { "presentation.\(document.id).\(document.updatedAt.timeIntervalSince1970)" }

  private func save() {
    guard isDraftReady else { return }
    guard model.updateDocumentSlides(document.id, title: draft.title, slides: draft.slides, expectedUpdatedAt: document.updatedAt,
                                    plan: draft.presentationPlan) else {
      failure = "成果物が別の画面で変更されたか、保存先に書き込めません。入力内容は下書きに残っています。"
      return
    }
    DraftStore.clear(draftKey); dismiss()
  }

  private func moveSlide(_ id: UUID, by offset: Int) {
    guard let index = draft.slides.firstIndex(where: { $0.id == id }) else { return }
    let target = index + offset
    guard draft.slides.indices.contains(target) else { return }
    InteractionFeedback.shared.send(.selection)
    withAnimation(reduceMotion ? nil : MemoraMotion.control) {
      draft.slides.swapAt(index, target)
    }
    if selectedSlideID == id { selectedSlideID = id }
  }

  private func duplicate(_ id: UUID) {
    guard draft.slides.count < 65, let index = draft.slides.firstIndex(where: { $0.id == id }) else { return }
    var copy = draft.slides[index]; copy.id = UUID()
    draft.slides.insert(copy, at: index + 1)
  }

  private func delete(_ id: UUID) {
    draft.slides.removeAll { $0.id == id }
    if selectedSlideID == id { selectedSlideID = draft.slides.first?.id }
  }
}
