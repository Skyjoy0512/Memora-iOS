import SwiftUI

/// The navigation drawer. Destinations are words only: the tab bar already
/// carries the icons. Below them stand the things a person looks for by sight,
/// folders by colour and people by face. Every row wraps with Dynamic Type.
struct FileSidebarView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize

  var onSearch: () -> Void
  var onHome: () -> Void
  var onLibrary: () -> Void
  var onJournal: () -> Void
  var onAskAI: () -> Void
  var onTools: () -> Void
  var onOpenTasks: () -> Void
  var onOpenDocuments: () -> Void
  var onOpenPeople: () -> Void
  var onOpenFolder: (UUID) -> Void
  var onOpenPerson: (UUID) -> Void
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

  /// Worked out when the records change, not while the drawer slides or a
  /// recording ticks. The panel is always mounted, so this would run all day.
  @State private var people: [Person] = []
  @State private var openTaskCount = 0

  private struct PeopleKey: Equatable {
    var records: Int
    var people: [String]
  }

  private static let folderLimit = 4
  private static let personLimit = 5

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

          SidebarRow(title: "ホーム", isSelected: isHome, action: onHome)
          SidebarRow(title: "ライブラリ", isSelected: isLibrary, action: onLibrary)
          SidebarRow(title: "ジャーナル", isSelected: isJournal, action: onJournal)
          SidebarRow(title: "Ask AI", isSelected: isAskAI, action: onAskAI)
          SidebarRow(title: "タスク", count: openTaskCount, action: onOpenTasks)
          SidebarRow(title: "成果物", count: model.documents.count, action: onOpenDocuments)
          SidebarRow(title: "マーケットプレイス", isSelected: model.isToolsPresented, action: onTools)

          let folders = Array(model.rootFolders.prefix(Self.folderLimit))
          if !folders.isEmpty {
            SidebarSectionTitle("フォルダ")
            folderGrid(folders)
          }

          // The word opens everyone; the faces open one person each.
          SidebarSectionButton(title: "人物", action: onOpenPeople)
          if !people.isEmpty { peopleRow(people) }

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
    .task(id: PeopleKey(records: model.collectionSearchRevision, people: model.people.map(\.name))) {
      people = Array(model.peopleByLastMeeting.prefix(Self.personLimit))
    }
    .task(id: model.tasksRevision) {
      openTaskCount = model.ownTasks.filter { !$0.isCompleted }.count
    }
  }

  private func folderGrid(_ folders: [MemoraSpace]) -> some View {
    let summaries = model.folderSummaries()
    let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.sm),
                        count: typeSize.isAccessibilitySize ? 1 : 2)
    return LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(folders) { folder in
        SidebarFolderTile(folder: folder, summary: summaries[folder.id], tone: model.tone(forFolder: folder.id)) {
          onOpenFolder(folder.id)
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .memoraEnter()
  }

  private func peopleRow(_ people: [Person]) -> some View {
    HStack(alignment: .top, spacing: 0) {
      ForEach(people) { person in
        Button {
          InteractionFeedback.shared.send(.tap)
          onOpenPerson(person.id)
        } label: {
          VStack(spacing: MemoraSpacing.xs) {
            PersonAvatar(name: person.name, size: 46, photoData: person.photoData)
            if !typeSize.isAccessibilitySize {
              Text(person.name)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(1)
            }
          }
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(person.name)のページ")
      }
      // Two people keep the same places they would have in a row of five.
      ForEach(people.count..<Self.personLimit, id: \.self) { _ in
        Color.clear.frame(maxWidth: .infinity).frame(height: 1)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .memoraEnter()
  }
}

private struct SidebarRow: View {
  var title: String
  var count = 0
  var isSelected = false
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Text(title)
          .font(isSelected ? MemoraTypography.rowTitle : MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(3)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        if count > 0 {
          Text("\(count)")
            .font(MemoraTypography.body.monospacedDigit())
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.horizontal, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .background(isSelected ? MemoraPalette.selection : Color.clear,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
    }
    .buttonStyle(.plain)
    .padding(.horizontal, MemoraSpacing.md)
    .memoraEnter()
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityLabel(title)
    .accessibilityValue(count > 0 ? "\(count)件" : "")
  }
}

/// One folder on its own colour, small enough for four to stand together.
private struct SidebarFolderTile: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var tone: MemoraTone
  var action: () -> Void

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(folder.name)
          .font(MemoraTypography.rowTitle)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        Spacer(minLength: 0)
        Text(summary.meetingCount > 0 ? "ノート\(summary.meetingCount)件" : summary.isEmpty ? "まだ空です" : "資料\(summary.sourceCount + summary.documentCount)件")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .lineLimit(1)
      }
      .padding(MemoraSpacing.md)
      .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
      .memoraTone(tone, radius: MemoraRadius.source)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.source, style: .continuous))
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isButton)
    .accessibilityLabel(folder.name)
    .accessibilityHint("フォルダを開きます")
  }
}

/// A heading that is also the way to the whole list.
private struct SidebarSectionButton: View {
  var title: String
  var action: () -> Void

  var body: some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      action()
    } label: {
      HStack(spacing: MemoraSpacing.sm) {
        Text(title)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
        Spacer(minLength: 0)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.xxl)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.top, MemoraSpacing.sm)
    .accessibilityLabel(title)
  }
}

private struct SidebarSectionTitle: View {
  var title: String
  init(_ title: String) { self.title = title }

  var body: some View {
    Text(title)
      .font(MemoraTypography.secondary)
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
