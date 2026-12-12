import SwiftUI

/// A folder's current knowledge, grouped by what it means for the work. Only
/// items supported by originals in this folder appear; nothing is generated for
/// display.
struct KnowledgeOverviewView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var folderID: UUID
  @State private var selectedItem: KnowledgeItem?
  @State private var ledgerRequest: LedgerRequest?
  @State private var buildRequested = false

  var body: some View {
    let items = model.knowledgeItems(inFolderIDs: model.aiEvidenceFolderIDs(for: folderID))
      .filter(\.isCurrent)
      .sorted { $0.effectiveAt > $1.effectiveAt }
    let decisions = items.filter { $0.kind == .decision }
    let questions = items.filter { $0.kind == .openQuestion }
    let others = items.filter { $0.kind != .decision && $0.kind != .openQuestion }

    NavigationStack {
      List {
        if let notice = model.knowledgeStatusNotice {
          Text(notice)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
        if items.isEmpty {
          let canBuild = model.canBuildKnowledge(forFolder: folderID) && !model.knowledgeLoadFailed
          MemoraEmptyState(
            icon: .brain,
            title: model.knowledgeLoadFailed ? "知識を読み込めませんでした" : "まだ知識はありません",
            message: model.knowledgeLoadFailed
              ? "記録はそのまま残っています。アプリを開き直すと再び読み込みます。"
              : buildRequested
                ? "記録から知識を作成しています。完了するとここに表示されます。"
                : "会議を録音したり資料を追加して要約ができると、決定事項や未解決事項がここにまとまります。",
            actionTitle: canBuild && !buildRequested ? "このフォルダの記録から作成" : nil,
            actionIcon: .sparkles,
            action: canBuild && !buildRequested ? {
              let count = model.buildKnowledge(forFolder: folderID)
              if count > 0 {
                buildRequested = true
                InteractionFeedback.shared.send(.success)
              }
            } : nil
          )
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
        } else {
          section("意思決定", items: decisions)
          section("未解決", items: questions)
          if !others.isEmpty { section("その他", items: others) }
          Text("内容は記録から抽出したものです。確認すると、以降の自動処理で上書きされにくくなります。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(MemoraPalette.background)
      .navigationTitle("知識")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: true) {
          Menu {
            Button("意思決定の履歴", icon: .clockArrowCirclepath) {
              ledgerRequest = LedgerRequest(kind: .decision)
            }
            Button("未解決事項の履歴", icon: .questionmarkBubble) {
              ledgerRequest = LedgerRequest(kind: .openQuestion)
            }
            Divider()
            Button("現在の状況を資料にする", icon: .docText) {
              if let document = model.saveLivingDocument(forFolder: folderID, mode: .overview) {
                dismiss()
                model.push(.document(document.id))
              }
            }
            Button("引き継ぎ資料を作成", icon: .person) {
              if let document = model.saveLivingDocument(forFolder: folderID, mode: .onboarding) {
                dismiss()
                model.push(.document(document.id))
              }
            }
            Button("今週の変化を資料にする", icon: .calendar) {
              if let document = model.saveLivingDocument(forFolder: folderID, mode: .weekly) {
                dismiss()
                model.push(.document(document.id))
              }
            }
            if model.canBuildKnowledge(forFolder: folderID) {
              Divider()
              Button("記録から知識を作成", icon: .sparkles) {
                let count = model.buildKnowledge(forFolder: folderID)
                if count > 0 {
                  buildRequested = true
                  InteractionFeedback.shared.send(.success)
                }
              }
            }
          } label: {
            Image(icon: .ellipsis)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Rectangle())
          }
          .accessibilityLabel("知識の履歴")
        }
        ToolbarActionItem(usesSystemBackground: true) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .sheet(item: $selectedItem) { item in
        KnowledgeItemDetailView(itemID: item.id) { meetingID, time in
          selectedItem = nil
          dismiss()
          model.push(.meetingCitation(meetingID, time))
        }
      }
      .sheet(item: $ledgerRequest) { request in
        KnowledgeLedgerView(folderID: folderID, kind: request.kind) { meetingID, time in
          ledgerRequest = nil
          selectedItem = nil
          dismiss()
          model.push(.meetingCitation(meetingID, time))
        }
      }
    }
  }

  @ViewBuilder
  private func section(_ title: String, items: [KnowledgeItem]) -> some View {
    if !items.isEmpty {
      Section {
        ForEach(items) { item in
          Button { selectedItem = item } label: {
            KnowledgeItemRow(item: item,
                             evidenceCount: item.evidenceIDs.count)
          }
          .buttonStyle(.plain)
          .accessibilityHint("根拠と確認の画面を開きます")
        }
      } header: {
        Text("\(title) \(items.count)")
          .font(MemoraTypography.secondary.weight(.medium))
          .foregroundStyle(MemoraPalette.textSecondary)
          .textCase(nil)
      }
    }
  }
}

private struct KnowledgeItemRow: View {
  var item: KnowledgeItem
  var evidenceCount: Int

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(item.currentValue)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(4)
        .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: MemoraSpacing.xs) {
        if item.reviewState == .unreviewed {
          Text("確認待ち")
            .foregroundStyle(MemoraPalette.textSecondary)
        } else if item.reviewState == .confirmed {
          Text("確認済み")
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        if item.status == .proposed { Text("提案") }
        if item.status == .disputed { Text("要確認") }
        Text("根拠\(evidenceCount)件")
      }
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
    }
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}


private struct LedgerRequest: Identifiable {
  var id: String { kind.rawValue }
  var kind: KnowledgeKind
}
