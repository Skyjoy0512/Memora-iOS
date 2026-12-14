import SwiftUI

/// The history of one kind of knowledge in a folder: the current answer,
/// pending change proposals, and values that were superseded, withdrawn or
/// resolved. A historical value is never presented as the current one.
struct KnowledgeLedgerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var folderID: UUID
  var kind: KnowledgeKind
  var onOpenRecord: ((UUID, TimeInterval) -> Void)? = nil
  @State private var selectedItem: KnowledgeItem?

  var body: some View {
    let items = model.knowledgeItems(inFolderIDs: model.aiEvidenceFolderIDs(for: folderID))
    let entries = KnowledgeLedger.entries(items: items, kind: kind)
    let rejected = KnowledgeLedger.rejectedEntries(items: items, kind: kind)
    NavigationStack {
      List {
        if entries.isEmpty && rejected.isEmpty {
          MemoraEmptyState(
            icon: .clockArrowCirclepath,
            title: kind == .decision ? "意思決定の履歴はありません" : "未解決事項の履歴はありません",
            message: "会議の要約から知識ができると、ここに変遷が残ります。"
          )
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
        }
        if !entries.isEmpty {
          Section {
            ForEach(entries) { entry in
              Button {
                selectedItem = entry.current ?? entry.proposals.first ?? entry.history.first
              } label: {
                row(entry)
              }
              .buttonStyle(.plain)
              .accessibilityHint("現在の内容と根拠を開きます")
            }
          } header: {
            Text(kind == .decision ? "意思決定 \(entries.count)件" : "未解決事項 \(entries.count)件")
              .font(MemoraTypography.secondary.weight(.medium))
              .foregroundStyle(MemoraPalette.textSecondary)
              .textCase(nil)
          } footer: {
            Text("現在の内容と、変更・撤回・解決された過去の内容を分けて表示しています。")
              .font(MemoraTypography.metadata)
          }
        }
        if !rejected.isEmpty {
          Section {
            ForEach(rejected) { entry in
              Button {
                selectedItem = entry.history.first
              } label: {
                rejectedRow(entry)
              }
              .buttonStyle(.plain)
              .accessibilityHint("却下した内容を開きます")
            }
          } header: {
            Text("却下した候補 \(rejected.count)件")
              .font(MemoraTypography.secondary.weight(.medium))
              .foregroundStyle(MemoraPalette.textSecondary)
              .textCase(nil)
          } footer: {
            Text("却下した内容は自動では再提示されません。内容を開くと候補に戻せます。")
              .font(MemoraTypography.metadata)
          }
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(MemoraPalette.background)
      .navigationTitle(kind == .decision ? "意思決定の履歴" : "未解決事項の履歴")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: true) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .sheet(item: $selectedItem) { item in
        KnowledgeItemDetailView(itemID: item.id, onOpenRecord: onOpenRecord)
      }
    }
  }

  private func rejectedRow(_ entry: KnowledgeLedgerEntry) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(entry.currentValue)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(4)
        .fixedSize(horizontal: false, vertical: true)
      HStack(spacing: MemoraSpacing.xs) {
        Text("却下")
        if let item = entry.history.first {
          Text(MemoraFormat.documentDate(item.effectiveAt))
        }
      }
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
    }
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private func row(_ entry: KnowledgeLedgerEntry) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(entry.currentValue)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(4)
        .fixedSize(horizontal: false, vertical: true)
      if entry.subject != entry.currentValue, !entry.subject.isEmpty {
        Text(entry.subject)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)
      }
      HStack(spacing: MemoraSpacing.xs) {
        if let current = entry.current {
          Text(current.status.label)
          Text(current.reviewState.label)
        } else if !entry.proposals.isEmpty {
          Text("提案")
          Text(entry.proposals.first?.reviewState.label ?? "")
        } else {
          Text("過去の記録")
        }
        if !entry.proposals.isEmpty {
          Text("変更提案\(entry.proposals.count)件")
        }
        if !entry.history.isEmpty {
          Text("過去\(entry.history.count)件")
        }
      }
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
    }
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}
