import SwiftUI

/// One piece of knowledge: what it says, what it is based on, how it changed,
/// and the person's decision about it. The original is never edited here.
struct KnowledgeItemDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var itemID: UUID
  /// Opens the original record at a playable position. The overview owns the
  /// sheet stack, so it dismisses both sheets and pushes the route.
  var onOpenRecord: ((UUID, TimeInterval) -> Void)? = nil
  @State private var isCorrecting = false
  @State private var isWorking = false
  @State private var failure: String?

  var body: some View {
    NavigationStack {
      Group {
        if let item = model.knowledgeItems.first(where: { $0.id == itemID }) {
          content(item)
        } else {
          MemoraEmptyState(illustration: .search, title: "この項目は見つかりません",
                           message: "元のファイルが削除されたか、別のワークスペースに移りました。")
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle(detailTitle)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .sheet(isPresented: $isCorrecting) {
      if let item = model.knowledgeItems.first(where: { $0.id == itemID }) {
        KnowledgeCorrectionSheet(item: item)
      }
    }
    .alert("変更できませんでした", isPresented: Binding(
      get: { failure != nil }, set: { if !$0 { failure = nil } }
    )) {
      Button("閉じる", role: .cancel) { failure = nil }
    } message: {
      Text(failure ?? "")
    }
  }

  private var detailTitle: String {
    model.knowledgeItems.first { $0.id == itemID }?.kind.label ?? "内容"
  }

  @ViewBuilder
  private func content(_ item: KnowledgeItem) -> some View {
    let evidence = model.knowledgeEvidence
      .filter { item.evidenceIDs.contains($0.id) }
      .sorted { ($0.audioStartTime ?? 0) < ($1.audioStartTime ?? 0) }
    let events = model.knowledgeEvents
      .filter { $0.knowledgeItemID == item.id }
      .sorted { $0.effectiveAt > $1.effectiveAt }
      .prefix(20)

    MemoraForm {
      Section {
        Text(item.currentValue)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineSpacing(3)
          .textSelection(.enabled)
          .accessibilityLabel("内容。\(item.currentValue)")
        if item.subject != item.currentValue {
          Text(item.subject)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      } footer: {
        MemoraFormFooter {
        Text("\(item.status.label)・\(item.reviewState.label)・\(item.origin.label)")
          .font(MemoraTypography.metadata)

        }
      }

      if item.reviewState == .unreviewed || item.reviewState == .confirmed {
        Section {
          if item.reviewState == .unreviewed, item.status.canBeConfirmed {
            Button {
              run { await model.confirmKnowledge(item.id) }
            } label: {
              Label("確認する", icon: .checkmark)
            }
            .disabled(isWorking)
          }
          if item.reviewState == .unreviewed {
            Button(role: .destructive) {
              run { await model.rejectKnowledge(item.id) }
            } label: {
              Label("却下", icon: .xmark)
            }
            .disabled(isWorking)
          }
          Button {
            isCorrecting = true
          } label: {
            Label("編集", icon: .pencil)
          }
          .disabled(isWorking)
        } footer: {
          MemoraFormFooter {
          Text("確認した内容は、あとから自動処理が勝手に置き換えません。")
            .font(MemoraTypography.metadata)

          }
        }
      }

      if item.reviewState == .rejected {
        Section {
          Button {
            run { await model.restoreKnowledge(item.id) }
          } label: {
            Label("候補に戻す", icon: .arrowCounterclockwise)
          }
          .disabled(isWorking)
        } footer: {
          MemoraFormFooter {
          Text("却下した内容は自動では再提示されません。必要なときだけ候補に戻せます。")
            .font(MemoraTypography.metadata)

          }
        }
      }

      Section {
        if evidence.isEmpty {
          Text(item.origin == .userEdit ? "本人が入力した内容です。" : "根拠を読み込めませんでした。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        } else {
          ForEach(evidence) { row in
            let time = playableTime(for: row)
            let onOpen: (() -> Void)? = time.map { start in
              { open(row.sourceID, at: start) }
            } ?? sourceOpen(row)
            KnowledgeEvidenceRow(evidence: row, sourceTitle: sourceTitle(row), onOpen: onOpen)
          }
        }
      } header: {
        MemoraFormHeader {
          Text("根拠 \(evidence.count)件")
        }
      }

      if !events.isEmpty {
        Section("変更履歴") {
          ForEach(Array(events)) { event in
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(event.eventType.label)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text(MemoraFormat.documentDate(event.effectiveAt))
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
              if let previous = event.previousValue, previous != event.newValue {
                Text("以前：\(previous)")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
              }
            }.memoraFormRow()
            .accessibilityElement(children: .combine)
          }
        }
      }
    }
  }

  /// A stored position is only offered while the segment and quote still match.
  /// A transcript edit that invalidates the citation leaves the text only.
  private func playableTime(for evidence: KnowledgeEvidence) -> TimeInterval? {
    guard evidence.sourceType == .meeting,
          let record = model.meeting(id: evidence.sourceID) else { return nil }
    let segment = evidence.transcriptSegmentID.flatMap { id in
      record.transcript.first { $0.id == id }
    }
    return KnowledgeAudioCitation.time(
      segmentID: evidence.transcriptSegmentID,
      segment: segment,
      quote: evidence.excerpt,
      storedStart: evidence.audioStartTime,
      hasAudio: record.hasTranscriptionAudio,
      duration: record.duration)
  }

  /// A source citation opens the imported source; its passage is on the page
  /// the row already shows.
  private func sourceOpen(_ evidence: KnowledgeEvidence) -> (() -> Void)? {
    guard evidence.sourceType == .source,
          model.source(id: evidence.sourceID) != nil else { return nil }
    return {
      dismiss()
      model.push(.projectSource(evidence.sourceID))
    }
  }

  private func open(_ meetingID: UUID, at time: TimeInterval) {
    if let onOpenRecord {
      onOpenRecord(meetingID, time)
    } else {
      dismiss()
      model.push(.meetingCitation(meetingID, time))
    }
  }

  private func sourceTitle(_ evidence: KnowledgeEvidence) -> String {
    switch evidence.sourceType {
    case .meeting:
      model.meeting(id: evidence.sourceID)?.displayTitle ?? "議事録"
    case .document:
      model.documents.first { $0.id == evidence.sourceID }?.displayTitle ?? "成果物"
    case .source:
      model.source(id: evidence.sourceID)?.title ?? "資料"
    case .task:
      model.tasks.first { $0.id == evidence.sourceID }?.title ?? "タスク"
    case .person:
      model.people.first { $0.id == evidence.sourceID }?.name ?? "人物"
    }
  }

  private func run(_ action: @escaping () async -> Bool) {
    guard !isWorking else { return }
    isWorking = true
    Task {
      let succeeded = await action()
      isWorking = false
      if !succeeded { failure = "保存できませんでした。空き容量と画面の状態を確認してください。" }
    }
  }
}
