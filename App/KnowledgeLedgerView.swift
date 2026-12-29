import SwiftUI

/// The history of one kind of knowledge in a folder: the current answer,
/// pending change proposals, and values that were superseded, withdrawn or
/// resolved. A historical value is never presented as the current one.
struct KnowledgeLedgerView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var folderID: UUID
  @State private var kind: KnowledgeKind
  var onOpenRecord: ((UUID, TimeInterval) -> Void)? = nil
  @State private var selectedItem: KnowledgeItem?
  @State private var documentFailure: String?

  init(folderID: UUID, kind: KnowledgeKind, onOpenRecord: ((UUID, TimeInterval) -> Void)? = nil) {
    self.folderID = folderID
    _kind = State(initialValue: kind)
    self.onOpenRecord = onOpenRecord
  }

  private struct LedgerDisplayRow: Identifiable {
    var id: String
    var item: KnowledgeItem
    var isHistory: Bool
    var replacedAt: Date?
  }

  private struct LedgerGroup: Identifiable {
    var id: String
    var title: String
    var rows: [LedgerDisplayRow]
  }

  private var knowledgeItems: [KnowledgeItem] {
    model.knowledgeItems(inFolderIDs: model.aiEvidenceFolderIDs(for: folderID))
  }

  var body: some View {
    let items = knowledgeItems
    let entries = KnowledgeLedger.entries(items: items, kind: kind)
    let rejected = KnowledgeLedger.rejectedEntries(items: items, kind: kind)
    let groups = makeGroups(entries)
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          MemoraSectionPicker(
            items: [KnowledgeKind.decision, KnowledgeKind.openQuestion],
            selection: $kind,
            title: { $0 == .decision ? "決まったこと" : "まだ決まっていない" },
            compact: true,
            showsTrack: true
          )
          .padding(.horizontal, MemoraSpacing.screen)
          .memoraEnter()

          if entries.isEmpty && rejected.isEmpty {
            MemoraEmptyState(
              illustration: kind == .decision ? .stamp : .signpost,
              title: kind == .decision ? "決まったことはまだありません" : "まだ決まっていないことはありません",
              message: "会議の要約から知識ができると、ここに変遷が残ります。"
            )
            .padding(.top, MemoraSpacing.section)
            .memoraEnter()
          } else {
            if groups.isEmpty {
              MemoraEmptyState(
                illustration: kind == .decision ? .stamp : .signpost,
                title: kind == .decision ? "決まったことはまだありません" : "まだ決まっていないことはありません",
                message: "会議の要約から知識ができると、ここに変遷が残ります。"
              )
              .padding(.top, MemoraSpacing.section)
              .memoraEnter()
            }
            ForEach(groups) { group in
              VStack(alignment: .leading, spacing: 0) {
                Text(group.title)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .padding(.bottom, MemoraSpacing.xs)
                  .memoraEnter()
                ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                  rowView(row, hasNext: index < group.rows.count - 1)
                    .memoraEnter()
                  if index < group.rows.count - 1 { MemoraRowDivider() }
                }
              }
              .padding(.horizontal, MemoraSpacing.screen)
            }
            if !rejected.isEmpty {
              rejectedSection(rejected)
            }
            if kind == .decision {
              Button {
                createLivingDocument(mode: .onboarding)
              } label: {
                HStack(spacing: MemoraSpacing.sm) {
                  Image(icon: .docRichtext, size: 20)
                  Text("引き継ぎの文書を作る")
                    .font(MemoraTypography.rowTitle)
                }
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(MemoraPalette.card, in: Capsule())
                .contentShape(Capsule())
              }
              .buttonStyle(MemoraRowButtonStyle())
              .clipShape(Capsule())
              .padding(.horizontal, MemoraSpacing.screen)
              .padding(.top, MemoraSpacing.md)
              .disabled(entries.isEmpty)
              .opacity(entries.isEmpty ? 0.4 : 1)
              .memoraEnter()
            }
          }
          if let documentFailure {
            Text(documentFailure)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
              .padding(.horizontal, MemoraSpacing.screen)
          }
        }
        .padding(.top, MemoraSpacing.sm)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      topBar(entries)
    }
    .toolbar(.hidden, for: .navigationBar)
    .memoraScreenEntrance()
    .sheet(item: $selectedItem) { item in
      KnowledgeItemDetailView(itemID: item.id, onOpenRecord: onOpenRecord)
    }
  }

  private func topBar(_ entries: [KnowledgeLedgerEntry]) -> some View {
    ZStack {
      Text(kind == .decision ? "決まったこと" : "まだ決まっていない")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .chevronLeft, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("戻る")
        Spacer(minLength: MemoraSpacing.touchTarget)
        Menu {
          Button("現在の状況を成果物にする", icon: .docText) {
            createLivingDocument(mode: .overview)
          }
          .disabled(entries.isEmpty)
          Button("引き継ぎの文書を作る", icon: .docRichtext) {
            createLivingDocument(mode: .onboarding)
          }
          .disabled(entries.isEmpty)
          Button("今週の変化を成果物にする", icon: .calendar) {
            createLivingDocument(mode: .weekly)
          }
          .disabled(entries.isEmpty)
          Divider()
          Button("閉じる", icon: .xmark) { dismiss() }
        } label: {
          Image(icon: .ellipsis, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("その他")
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.vertical, MemoraSpacing.xs)
    .background(MemoraPalette.background)
  }

  private func makeGroups(_ entries: [KnowledgeLedgerEntry]) -> [LedgerGroup] {
    var rows: [LedgerDisplayRow] = []
    for entry in entries {
      if let current = entry.current {
        rows.append(LedgerDisplayRow(id: current.id.uuidString, item: current,
                                     isHistory: false, replacedAt: nil))
      }
      for proposal in entry.proposals {
        rows.append(LedgerDisplayRow(id: proposal.id.uuidString, item: proposal,
                                     isHistory: false, replacedAt: nil))
      }
      for history in entry.history {
        rows.append(LedgerDisplayRow(id: history.id.uuidString, item: history,
                                     isHistory: true,
                                     replacedAt: entry.current?.effectiveAt))
      }
    }
    rows.sort { first, second in
      if first.item.effectiveAt != second.item.effectiveAt {
        return first.item.effectiveAt > second.item.effectiveAt
      }
      return first.id < second.id
    }
    var order: [String] = []
    var titles: [String: String] = [:]
    var grouped: [String: [LedgerDisplayRow]] = [:]
    for row in rows {
      let title = groupTitle(row.item)
      let key = title
      if grouped[key] == nil {
        order.append(key)
        titles[key] = title
      }
      grouped[key, default: []].append(row)
    }
    return order.map { key in
      LedgerGroup(id: key, title: titles[key] ?? key, rows: grouped[key] ?? [])
    }
  }

  private func groupTitle(_ item: KnowledgeItem) -> String {
    let date = Self.dayFormatter.string(from: item.effectiveAt)
    let source = item.sourceIDs.compactMap { sourceTitle($0) }.first
    guard let source, !source.isEmpty else { return date }
    return "\(date) \(source)"
  }

  private func sourceTitle(_ id: UUID) -> String? {
    if let meeting = model.meeting(id: id) { return meeting.displayTitle }
    if let source = model.source(id: id) { return source.title }
    return nil
  }

  private func rowView(_ row: LedgerDisplayRow, hasNext: Bool) -> some View {
    let item = row.item
    return Button {
      InteractionFeedback.shared.send(.tap)
      selectedItem = item
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(item.currentValue)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(row.isHistory ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .lineLimit(4)
            .fixedSize(horizontal: false, vertical: true)
          Text(metaText(row))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        trailingStatus(row)
      }
      .padding(.vertical, MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityHint("現在の内容と根拠を開きます")
  }

  private func metaText(_ row: LedgerDisplayRow) -> String {
    if row.isHistory {
      if let replacedAt = row.replacedAt {
        return "\(Self.monthDayFormatter.string(from: replacedAt))に変わりました"
      }
      return "過去の決定"
    }
    var parts: [String] = []
    let people = row.item.relatedPersonIDs.compactMap { model.person(id: $0)?.name }
    if !people.isEmpty { parts.append(people.joined(separator: "、")) }
    parts.append("根拠 \(row.item.evidenceIDs.count)件")
    return parts.joined(separator: " · ")
  }

  @ViewBuilder
  private func trailingStatus(_ row: LedgerDisplayRow) -> some View {
    if row.isHistory {
      badge("前の決定")
    } else if isWaiting(row.item) {
      badge("確認待ち")
    } else {
      Image(icon: .checkmarkCircle, size: 20)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
    }
  }

  private func isWaiting(_ item: KnowledgeItem) -> Bool {
    item.reviewState != .confirmed
      || item.status == .proposed || item.status == .disputed
  }

  private func badge(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.sm)
      .padding(.vertical, MemoraSpacing.xs)
      .background(MemoraPalette.selection, in: Capsule())
  }

  @ViewBuilder
  private func rejectedSection(_ rejected: [KnowledgeLedgerEntry]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("却下した候補 \(rejected.count)件")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.bottom, MemoraSpacing.xs)
      ForEach(Array(rejected.enumerated()), id: \.element.id) { index, entry in
        Button {
          selectedItem = entry.history.first
        } label: {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(entry.currentValue)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textSecondary)
              .lineLimit(4)
              .multilineTextAlignment(.leading)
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
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("却下した内容を開きます")
        if index < rejected.count - 1 { MemoraRowDivider() }
      }
      Text("却下した内容は自動では再提示されません。内容を開くと候補に戻せます。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.top, MemoraSpacing.sm)
    }
    .padding(.horizontal, MemoraSpacing.screen)
    .padding(.top, MemoraSpacing.lg)
  }

  private func createLivingDocument(mode: LivingDocumentMode) {
    guard let document = model.saveLivingDocument(forFolder: folderID, mode: mode) else {
      documentFailure = "文書を作成できませんでした。元の記録を確認して、もう一度お試しください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    dismiss()
    model.push(.document(document.id))
  }

  private static let dayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M月d日(E)"
    return formatter
  }()

  private static let monthDayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d"
    return formatter
  }()
}
