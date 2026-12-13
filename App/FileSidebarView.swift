import SwiftUI

/// The drawer from the Work_v2 frame. It keeps the repository's real
/// destinations, but the primary order is Home / Library / AskAI / Marketplace;
/// Tasks, Documents and People follow as ordinary rows so no existing route
/// disappears and every row wraps with Dynamic Type.
struct FileSidebarView: View {
  @Environment(MemoraModel.self) private var model

  var onSearch: () -> Void
  var onHome: () -> Void
  var onLibrary: () -> Void
  var onAskAI: () -> Void
  var onTools: () -> Void
  var onOpenTasks: () -> Void
  var onOpenDocuments: () -> Void
  var onOpenPeople: () -> Void
  var onOpenRecord: (UUID) -> Void
  var onOpenProjectChat: (UUID) -> Void
  var onOpenAskHistory: () -> Void
  var onNewChat: () -> Void
  var onSettings: () -> Void

  private var searchDestinationTitle: String {
    if model.isToolsPresented { return "マーケットプレイス" }
    switch model.selectedTab {
    case .home: return "ホーム"
    case .library: return "ライブラリ"
    case .askAI: return "Ask AI"
    }
  }

  private var recentMeetings: [Meeting] {
    Array(model.meetings
      .filter { !SampleContent.isSample(meetingID: $0.id) }
      .sorted { $0.createdAt > $1.createdAt }
      .prefix(4))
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
          SidebarRow(title: "ホーム", icon: .house,
                        isSelected: !model.isToolsPresented && model.selectedTab == .home,
                        action: onHome)
          SidebarRow(title: "ライブラリ", icon: .folder,
                        isSelected: !model.isToolsPresented && model.selectedTab == .library,
                        action: onLibrary)
          SidebarRow(title: "AskAI", icon: .chatBubble,
                        isSelected: !model.isToolsPresented && model.selectedTab == .askAI,
                        action: onAskAI)
          SidebarRow(title: "マーケットプレイス", icon: .bag,
                        isSelected: model.isToolsPresented,
                        action: onTools)

          SidebarRow(title: "タスク", icon: .checkmarkSquare, action: onOpenTasks)
          SidebarRow(title: "資料", icon: .docRichtext, action: onOpenDocuments)
          SidebarRow(title: "人物", icon: .person2, action: onOpenPeople)

          if !recentMeetings.isEmpty {
            SidebarSectionTitle("最近の項目")
            ForEach(recentMeetings) { meeting in
              SidebarChatRowView(icon: .docText, title: meeting.displayTitle) {
                onOpenRecord(meeting.id)
              }
            }
          }

          if !chatRows.isEmpty {
            SidebarSectionTitle("チャット履歴")
              .padding(.top, 18)
            ForEach(chatRows) { row in
              SidebarChatRowView(icon: row.icon, title: row.title) {
                switch row {
                case .project(let thread): onOpenProjectChat(thread.id)
                case .askAI: onOpenAskHistory()
                }
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
        .padding(.bottom, 24)
      }
      .scrollIndicators(.hidden)

      SidebarAccountFooter {
        onSettings()
      } onNewChat: {
        onNewChat()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(MemoraPalette.secondaryBackground.ignoresSafeArea())
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("sidebar.navigation")
  }

}

private struct SidebarRow: View {
  var title: String
  var icon: MemoraIcon
  var isSelected = false
  var action: () -> Void

  @ScaledMetric(relativeTo: .body) private var textSize: CGFloat = 18

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: 10) {
        MemoraInterfaceIcon(icon: icon)
        Text(title)
          .font(.system(size: textSize, weight: isSelected ? .medium : .regular))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(3)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
      }
      .padding(.leading, 27)
      .padding(.trailing, 16)
      .frame(minHeight: 46)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityLabel(title)
  }
}

private struct SidebarSectionTitle: View {
  var title: String
  init(_ title: String) { self.title = title }

  var body: some View {
    Text(title)
      .font(.system(size: 12))
      .foregroundStyle(Color(red: 0.26, green: 0.26, blue: 0.26))
      .padding(.leading, 27)
      .padding(.bottom, 8)
      .padding(.top, 16)
      .accessibilityAddTraits(.isHeader)
  }
}

private struct SidebarChatRowView: View {
  var icon: MemoraIcon
  var title: String
  var action: () -> Void

  @ScaledMetric(relativeTo: .body) private var textSize: CGFloat = 16

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: 10) {
        Image(icon: icon, size: 20)
          .frame(width: 20, height: 20)
          .foregroundStyle(Color(red: 0.38, green: 0.38, blue: 0.38))
        Text(title)
          .font(.system(size: textSize))
          .foregroundStyle(Color(red: 0.38, green: 0.38, blue: 0.38))
          .lineLimit(1)
          .truncationMode(.tail)
        Spacer(minLength: 0)
      }
      .padding(.leading, 27)
      .padding(.trailing, 16)
      .frame(minHeight: 41)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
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

  var icon: MemoraIcon {
    switch self {
    case .project: .chatBubble
    case .askAI: .sparkles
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
