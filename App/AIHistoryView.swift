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
    let linkedIDs = Set(entries.compactMap(\.webResearchReportID))
    let scopedReports = model.webResearchReports.filter {
      $0.workspaceID == model.currentTeamID && !linkedIDs.contains($0.id)
    }
    let legacyReports = scopedReports.filter {
      CollectionSearch.matches(query, fields: [$0.query, $0.answer])
    }
    NavigationStack {
      Group {
        if scopedEntries.isEmpty && scopedReports.isEmpty {
          MemoraEmptyState(icon: .clockArrowCirclepath, title: "まだ履歴がありません",
            message: "この範囲で質問すると、ここに履歴が表示されます。")
        } else if filteredEntries.isEmpty && legacyReports.isEmpty {
          MemoraEmptyState(icon: .magnifyingglass, title: "見つかりませんでした",
            message: "別の語句を入力してください。")
        } else {
          MemoraList {
            ForEach(filteredEntries) { entry in
              NavigationLink {
                AIHistoryDetailView(entry: entry, ask: ask, continueConversation: continueConversation,
                  openProjectAction: { id in dismiss(); model.openProject(id) })
              } label: {
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(entry.question)
                    .font(MemoraTypography.body.weight(.medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Text("\(entry.scopeLabel) · \(MemoraFormat.dateTime(entry.createdAt))")
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, MemoraSpacing.xs)
              }
              .navigationLinkIndicatorVisibility(.hidden)
              .memoraRowSeparatorGuides(leadingInset: 0)
            }
            .onDelete { indexSet in
              for index in indexSet where filteredEntries.indices.contains(index) {
                delete(filteredEntries[index].id)
              }
            }
            if !legacyReports.isEmpty {
              Section("Web検索") {
                ForEach(legacyReports) { report in
                  NavigationLink {
                    WebResearchDetailView(reportID: report.id, openProjectAction: { id in dismiss(); model.openProject(id) })
                  } label: {
                    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                      Text(report.query).font(MemoraTypography.body.weight(.medium)).lineLimit(2)
                      Text(MemoraFormat.dateTime(report.createdAt)).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, MemoraSpacing.xs)
                  }
                  .navigationLinkIndicatorVisibility(.hidden)
                  .memoraRowSeparatorGuides(leadingInset: 0)
                }
                .onDelete { offsets in for index in offsets where legacyReports.indices.contains(index) { _ = model.deleteWebResearch(legacyReports[index].id) } }
              }
            }
          }
        }
      }
      .navigationTitle("質問履歴")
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
          ToolbarIconButton("完了", icon: .checkmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }
}
