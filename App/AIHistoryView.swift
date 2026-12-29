import SwiftUI

struct AIHistoryView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var query = ""
  @State private var isSearching = false
  var entries: [AIConversationEntry]
  /// Asks the stored question again, as a separate choice from reading it.
  var ask: (String) -> Void
  var continueConversation: ((AIConversationEntry) -> Void)?
  var delete: (UUID) -> Void

  var body: some View {
    let scopedEntries = entries.filter { $0.episode?.workspaceID == model.currentTeamID && $0.episode?.personIDs.first == model.aiPersonScopeID }
    let filteredEntries = AIHistorySearch.matching(scopedEntries, query: query)
      .sorted { $0.createdAt > $1.createdAt }
    let linkedIDs = Set(entries.compactMap(\.webResearchReportID))
    let scopedReports = model.webResearchReports.filter {
      $0.workspaceID == model.currentTeamID && !linkedIDs.contains($0.id)
    }
    let legacyReports = scopedReports.filter {
      CollectionSearch.matches(query, fields: [$0.query, $0.answer])
    }
    let groups = dateGroups(filteredEntries)
    NavigationStack {
      Group {
        if scopedEntries.isEmpty && scopedReports.isEmpty {
          MemoraEmptyState(illustration: .chat, title: "まだ履歴がありません",
            message: "この範囲で質問すると、ここに履歴が表示されます。")
        } else if filteredEntries.isEmpty && legacyReports.isEmpty {
          MemoraEmptyState(illustration: .search, title: "見つかりませんでした",
            message: "別の語句を入力してください。")
        } else {
          MemoraList {
            ForEach(groups) { group in
              groupSection(group)
            }
            if !legacyReports.isEmpty {
              legacySection(legacyReports)
            }
          }
        }
      }
      .navigationTitle("チャット履歴")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar(isSearching ? .hidden : .visible, for: .navigationBar)
      .safeAreaInset(edge: .top, spacing: 0) {
        if isSearching {
          ToolbarSearchField(text: $query, isPresented: $isSearching, prompt: "質問・回答を検索")
        }
      }
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false) {
          ToolbarIconButton("履歴を検索", icon: .magnifyingglass) {
            isSearching = true
          }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private func groupSection(_ group: HistoryDateGroup) -> some View {
    Section {
      ForEach(Array(group.entries.enumerated()), id: \.element.id) { _, entry in
        entryRow(entry)
      }
      .onDelete { indexSet in
        for index in indexSet where group.entries.indices.contains(index) {
          delete(group.entries[index].id)
        }
      }
    } header: {
      Text(group.title)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .textCase(nil)
        .memoraEnter()
    }
  }

  private func entryRow(_ entry: AIConversationEntry) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      dismiss()
      continueConversation?(entry)
    } label: {
      historyRow(entry)
    }
    .buttonStyle(MemoraRowButtonStyle())
    .memoraRowSeparatorGuides(leadingInset: 0)
    .memoraEnter()
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      Button("削除", icon: .trash, role: .destructive) { delete(entry.id) }
        .accessibilityLabel("\(entry.question)を削除")
    }
  }

  @ViewBuilder
  private func legacySection(_ reports: [WebResearchReport]) -> some View {
    Section("Web検索") {
      ForEach(reports) { report in
        legacyRow(report)
      }
      .onDelete { offsets in
        for index in offsets where reports.indices.contains(index) {
          _ = model.deleteWebResearch(reports[index].id)
        }
      }
    }
  }

  private func legacyRow(_ report: WebResearchReport) -> some View {
    NavigationLink {
      WebResearchDetailView(reportID: report.id, openProjectAction: { id in
        dismiss()
        model.openProject(id)
      })
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(report.query)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Text(MemoraFormat.dateTime(report.createdAt))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.vertical, MemoraSpacing.xs)
    }
    .navigationLinkIndicatorVisibility(.hidden)
    .memoraRowSeparatorGuides(leadingInset: 0)
  }

  private func historyRow(_ entry: AIConversationEntry) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(entry.question)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(2)
        .multilineTextAlignment(.leading)
      HStack(spacing: MemoraSpacing.xs) {
        if let folderID = entry.episode?.projectIDs.first, model.space(id: folderID) != nil {
          MemoraToneDot(tone: model.tone(forFolder: folderID))
        }
        Text("\(entry.scopeLabel) · \(MemoraFormat.meetingTime(entry.createdAt))")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, MemoraSpacing.xs)
    .contentShape(Rectangle())
  }

  private func dateGroups(_ entries: [AIConversationEntry]) -> [HistoryDateGroup] {
    let calendar = Calendar.current
    let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.createdAt) }
    return grouped.keys.sorted(by: >).map { day in
      HistoryDateGroup(date: day, title: dateTitle(day), entries: grouped[day] ?? [])
    }
  }

  private func dateTitle(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "今日" }
    if calendar.isDateInYesterday(date) { return "昨日" }
    return MemoraFormat.dueDate(date)
  }
}

private struct HistoryDateGroup: Identifiable {
  var date: Date
  var title: String
  var entries: [AIConversationEntry]
  var id: Date { date }
}
