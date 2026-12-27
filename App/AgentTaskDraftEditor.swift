import SwiftUI

struct AgentTaskDraftEditor: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var draft: AgentTaskDraft
  @State private var hasDueDate: Bool
  @State private var dueDate: Date
  @State private var editingDraft: AgentTaskDraft?
  private var approvalID: UUID?
  private var save: ((AgentTaskDraft) -> Void)?

  init(draft: AgentTaskDraft, save: @escaping (AgentTaskDraft) -> Void) {
    _draft = State(initialValue: draft)
    _hasDueDate = State(initialValue: draft.dueDate != nil)
    _dueDate = State(initialValue: draft.dueDate ?? .now)
    self.save = save
  }

  /// The batch review sheet: pick candidates, edit one, then add them all.
  init(approvalID: UUID) {
    _draft = State(initialValue: AgentTaskDraft(title: "", detail: ""))
    _hasDueDate = State(initialValue: false)
    _dueDate = State(initialValue: .now)
    self.approvalID = approvalID
  }

  var body: some View {
    if let approvalID {
      reviewBody(approvalID: approvalID)
    } else {
      editBody
    }
  }

  // MARK: - Batch review

  @ViewBuilder
  private func reviewBody(approvalID: UUID) -> some View {
    let approval = model.pendingAgentApproval?.id == approvalID ? model.pendingAgentApproval : nil
    let drafts = approval?.taskDrafts ?? []
    let selectable = drafts.filter { !AgentApprovalCard.matchesExistingTask($0, in: model.tasks) }
    let selectedCount = selectable.filter(\.isSelected).count
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          reviewHeader
          Text("回答から\(drafts.count)件見つかりました。追加するものを選んでください。")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
          VStack(spacing: 0) {
            ForEach(Array(drafts.enumerated()), id: \.element.id) { index, item in
              AgentTaskDraftList.Row(draft: item, update: { edited in
                model.editAgentTaskDraft(edited, approvalID: approvalID)
              }, onEdit: { editingDraft = item })
                .padding(.vertical, MemoraSpacing.xs)
              if index < drafts.count - 1 {
                MemoraRowDivider(trailingInset: MemoraSpacing.lg)
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, MemoraSpacing.sm)
          .background(MemoraPalette.card)
          .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        Button {
          addSelected(approvalID: approvalID, drafts: drafts)
        } label: {
          Text("\(selectedCount)件を追加")
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(height: 52))
        .disabled(selectedCount == 0)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.lg)
        .background(MemoraPalette.background)
      }
    }
    .sheet(item: $editingDraft) { item in
      AgentTaskDraftEditor(draft: item) { edited in
        model.editAgentTaskDraft(edited, approvalID: approvalID)
      }
    }
    .interactiveDismissDisabled()
    .presentationDetents([.fraction(0.75), .large])
    .presentationDragIndicator(.hidden)
    .presentationBackground(MemoraPalette.background)
    .onChange(of: model.pendingAgentApproval?.id) { _, id in
      if id != approvalID { dismiss() }
    }
  }

  private var reviewHeader: some View {
    ZStack {
      Text("タスクにする")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          closeReview()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: 0)
      }
    }
  }

  private func closeReview() {
    guard let approvalID else { dismiss(); return }
    guard let approval = model.pendingAgentApproval, approval.id == approvalID else { dismiss(); return }
    for item in approval.taskDrafts ?? [] where AgentApprovalCard.matchesExistingTask(item, in: model.tasks) {
      var duplicate = item
      duplicate.isSelected = false
      model.editAgentTaskDraft(duplicate, approvalID: approvalID)
    }
    model.resolveAgentApproval(false, approvalID: approvalID)
    dismiss()
  }

  private func addSelected(approvalID: UUID, drafts: [AgentTaskDraft]) {
    guard let approval = model.pendingAgentApproval, approval.id == approvalID else { dismiss(); return }
    for item in drafts where AgentApprovalCard.matchesExistingTask(item, in: model.tasks) {
      var duplicate = item
      duplicate.isSelected = false
      model.editAgentTaskDraft(duplicate, approvalID: approvalID)
    }
    InteractionFeedback.shared.send(.success)
    model.resolveAgentApproval(true, approvalID: approvalID)
    dismiss()
  }

  // MARK: - Single draft edit

  private var editBody: some View {
    NavigationStack {
      MemoraForm {
        Section {
          TextField("タイトル", text: $draft.title)
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("詳細").font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
            TextEditor(text: $draft.detail)
              .frame(minHeight: 100)
              .scrollContentBackground(.hidden)
              .accessibilityLabel("詳細")
          }
          TextField("担当者（未設定でも登録できます）", text: $draft.assignee)
        }
        Section {
          Toggle("期限を設定", isOn: $hasDueDate)
          if hasDueDate { DatePicker("期限", selection: $dueDate, displayedComponents: .date) }
        }
        if !editedDraft.isValid {
          Text("タイトルは1〜500文字、詳細は4,000文字、担当者は120文字以内にしてください。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .tint(MemoraPalette.textPrimary)
      .navigationTitle("タスク候補を編集").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("候補に反映") {
            save?(editedDraft)
            dismiss()
          }
          .disabled(!editedDraft.isValid)
        }
      }
    }
  }

  private var editedDraft: AgentTaskDraft {
    var copy = draft
    copy.dueDate = hasDueDate ? Calendar.current.startOfDay(for: dueDate) : nil
    return copy
  }
}
