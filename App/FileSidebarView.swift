import SwiftUI

/// The navigation drawer. Primary destinations follow the approved order
/// (Home / Library / Journal / Ask AI / Marketplace), then Tasks, Documents
/// and People. Every row wraps with Dynamic Type and keeps its spoken name.
struct FileSidebarView: View {
  @Environment(MemoraModel.self) private var model

  var onSearch: () -> Void
  var onHome: () -> Void
  var onLibrary: () -> Void
  var onJournal: () -> Void
  var onAskAI: () -> Void
  var onTools: () -> Void
  var onOpenTasks: () -> Void
  var onOpenDocuments: () -> Void
  var onOpenPeople: () -> Void
  var onOpenRecord: (UUID) -> Void
  var onOpenProjectChat: (UUID) -> Void
  var onOpenAskHistory: () -> Void
  var onSettings: () -> Void

  private var searchDestinationTitle: String {
    if model.isToolsPresented { return "マーケットプレイス" }
    switch model.selectedTab {
    case .home: return "ホーム"
    case .library: return "ライブラリ"
    case .journal: return "ジャーナル"
    case .askAI: return "Ask AI"
    }
  }

  private var recentMeetings: [Meeting] {
    Array(model.meetings
      .filter { !SampleContent.isSample(meetingID: $0.id) }
      .sorted { $0.createdAt > $1.createdAt }
      .prefix(4))
  }

  /// Only a folder's chat has a colour; a question to everything has none.
  private func tone(for row: SidebarChatRow) -> MemoraTone? {
    guard case .project(let thread) = row else { return nil }
    return model.tone(forFolder: thread.projectID)
  }

  private var chatRows: [SidebarChatRow] {
    var rows: [SidebarChatRow] = model.projectChats
      .sorted { $0.updatedAt > $1.updatedAt }
      .prefix(5)
      .map { .project($0) }
    rows += model.aiHistory
      .sorted { $0.createdAt > $1.createdAt }
      .prefix(3)
      .map { .askAI($0) }
    return Array(rows.prefix(7))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SidebarHeaderView(searchDestinationTitle: searchDestinationTitle, onSearch: onSearch)

      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          let isHome = !model.isToolsPresented && model.selectedTab == .home
          let isLibrary = !model.isToolsPresented && model.selectedTab == .library
          let isJournal = !model.isToolsPresented && model.selectedTab == .journal
          let isAskAI = !model.isToolsPresented && model.selectedTab == .askAI

          SidebarRow(title: "ホーム", icon: isHome ? .houseFill : .house, isSelected: isHome, action: onHome)
          SidebarRow(title: "ライブラリ", icon: .folder, isSelected: isLibrary, action: onLibrary)
          SidebarRow(title: "ジャーナル", icon: .journal, isSelected: isJournal, action: onJournal)
          SidebarRow(title: "Ask AI", icon: .chatBubble, isSelected: isAskAI, action: onAskAI)
          SidebarRow(title: "マーケットプレイス", icon: .bag,
                     isSelected: model.isToolsPresented, action: onTools)

          SidebarRow(title: "タスク", icon: .checkmarkSquare, action: onOpenTasks)
          SidebarRow(title: "成果物", icon: .docRichtext, action: onOpenDocuments)
          SidebarRow(title: "人物", icon: .person2, action: onOpenPeople)

          if !recentMeetings.isEmpty {
            SidebarSectionTitle("最近の項目")
            ForEach(recentMeetings) { meeting in
              SidebarChatRowView(title: meeting.displayTitle, tone: model.tone(for: meeting)) {
                onOpenRecord(meeting.id)
              }
            }
          }

          if !chatRows.isEmpty {
            SidebarSectionTitle("チャット履歴")
              .padding(.top, MemoraSpacing.xl)
            ForEach(chatRows) { row in
              SidebarChatRowView(title: row.title, tone: tone(for: row)) {
                switch row {
                case .project(let thread): onOpenProjectChat(thread.id)
                case .askAI: onOpenAskHistory()
                }
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 0)
        .padding(.bottom, MemoraSpacing.xxl)
      }
      .scrollIndicators(.hidden)

      SidebarAccountFooter {
        onSettings()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(MemoraPalette.secondaryBackground.ignoresSafeArea())
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("sidebar.navigation")
    .memoraScreenEntrance()
  }

}

private struct SidebarRow: View {
  var title: String
  var icon: MemoraIcon
  var isSelected = false
  var showsDisclosure = false
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: 22)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: 22, height: 22)
          .accessibilityHidden(true)
        Text(title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(3)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if showsDisclosure {
          MemoraDisclosureArrow()
        }
      }
      .padding(.horizontal, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.page)
      .background(isSelected ? MemoraPalette.selection : Color.clear,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
    }
    .buttonStyle(.plain)
    .padding(.horizontal, MemoraSpacing.md)
    .memoraEnter()
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityLabel(title)
  }
}

private struct SidebarSectionTitle: View {
  var title: String
  init(_ title: String) { self.title = title }

  var body: some View {
    Text(title)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .padding(.leading, MemoraSpacing.xxl)
      .padding(.top, MemoraSpacing.lg)
      .padding(.bottom, MemoraSpacing.xs)
      .accessibilityAddTraits(.isHeader)
  }
}

private struct SidebarChatRowView: View {
  var title: String
  var tone: MemoraTone?
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        if let tone { MemoraToneDot(tone: tone) }
        Text(title)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)
      }
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.xxl)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .memoraEnter()
    .accessibilityLabel(title)
  }
}

private enum SidebarChatRow: Identifiable {
  case project(ProjectChatThread)
  case askAI(AIConversationEntry)

  var id: String {
    switch self {
    case .project(let thread): "project-\(thread.id.uuidString)"
    case .askAI(let entry): "ai-\(entry.id.uuidString)"
    }
  }

  var title: String {
    let raw: String
    switch self {
    case .project(let thread): raw = thread.title
    case .askAI(let entry):
      raw = entry.question.components(separatedBy: .newlines)
        .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? "Ask AI"
    }
    let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    return cleaned.isEmpty ? "新しいチャット" : String(cleaned.prefix(80))
  }
}
