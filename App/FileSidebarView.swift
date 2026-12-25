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
          SidebarRow(title: "Ask AI", icon: .chatBubble,
                        isSelected: !model.isToolsPresented && model.selectedTab == .askAI,
                        action: onAskAI)
          SidebarRow(title: "マーケットプレイス", icon: .bag,
                        isSelected: model.isToolsPresented, showsDisclosure: true,
                        action: onTools)

          SidebarRow(title: "タスク", icon: .checkmarkSquare, showsDisclosure: true, action: onOpenTasks)
          SidebarRow(title: "資料", icon: .docRichtext, showsDisclosure: true, action: onOpenDocuments)
          SidebarRow(title: "人物", icon: .person2, showsDisclosure: true, action: onOpenPeople)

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
              .padding(.top, MemoraSpacing.xl)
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
        .padding(.top, MemoraSpacing.sm)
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
        MemoraInterfaceIcon(icon: icon)
        Text(title)
          .font(MemoraTypography.body.weight(isSelected ? .medium : .regular))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(3)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if showsDisclosure {
          MemoraDisclosureArrow()
        }
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .frame(minHeight: MemoraSpacing.rowMinHeight)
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
      .font(MemoraTypography.metadata.weight(.medium))
      .foregroundStyle(MemoraPalette.textSecondary)
      .padding(.leading, MemoraSpacing.screen)
      .padding(.bottom, MemoraSpacing.sm)
      .padding(.top, MemoraSpacing.md)
      .accessibilityAddTraits(.isHeader)
  }
}

private struct SidebarChatRowView: View {
  var icon: MemoraIcon
  var title: String
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon, size: MemoraIconMetrics.glyph)
          .frame(width: MemoraIconMetrics.slot, height: MemoraIconMetrics.slot)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)
        Spacer(minLength: 0)
      }
      .padding(.horizontal, MemoraSpacing.screen)
      .frame(minHeight: MemoraSpacing.rowMinHeight)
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
    case .askAI: .chatBubble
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
