import SwiftUI

struct ProjectChatView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var threadID: UUID
  @State private var isRenaming = false
  @State private var isDeleting = false
  @State private var editingTask: MemoraTask?
  @State private var viewingPhoto: ProjectPhoto?
  @State private var sourceMissing = false
  @State private var transcriptHeight: CGFloat = 0
  @State private var sentQuestion = false

  var body: some View {
    if let thread = model.projectChat(id: threadID) {
      let isBusy = model.projectChatBusyIDs.contains(threadID)
      let newestReplyID = sentQuestion && !isBusy && thread.messages.last?.role == .assistant ? thread.messages.last?.id : nil
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 24) {
            if let projectID = thread.projectID, let project = model.space(id: projectID) {
              Text(project.name).font(MemoraTypography.metadata).foregroundStyle(.secondary)
            } else {
              Text("フォルダの所属を解除した会話です。履歴の閲覧はできます。")
                .font(MemoraTypography.secondary).foregroundStyle(.secondary)
            }
            ForEach(thread.messages) { message in
              VStack(alignment: .leading, spacing: 12) {
                if message.role == .user {
                  AIUserMessageView(text: message.text) { model.composerDraft = message.text }
                } else {
                  AIResponseText(text: message.text)
                }
                if message.role == .assistant {
                  AIResponseActionBar(text: message.text, retry: {})
                  if !message.citations.isEmpty {
                    DisclosureGroup("出典") {
                      ForEach(message.citations) { citation in
                        Button { open(citation, projectID: thread.projectID) } label: {
                          HStack(spacing: MemoraSpacing.sm) {
                            MemoraFileIcon(kind: citation.photo != nil ? .image : citationFileKind(citation) ?? .text, size: 20)
                            Text(citationLabel(citation)).multilineTextAlignment(.leading)
                          }
                          .font(MemoraTypography.metadata)
                          .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .tint(MemoraPalette.textPrimary)
                      }
                    }
                  }
                  if let engine = message.engineLabel { Text(engine).font(MemoraTypography.metadata).foregroundStyle(.secondary) }
                }
              }
              .conversationReplySpace(message.id == newestReplyID, visibleHeight: transcriptHeight)
              .id(message.id)
            }
            if let stage = model.projectChatStages[threadID] {
              VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
                ProjectChatStreamingReply(threadID: threadID)
                ProjectChatWaitingStatus(threadID: threadID, stage: stage)
                Button("回答を停止", icon: .stopFill) { model.cancelProjectChat(threadID) }
                  .frame(minHeight: 44).tint(MemoraPalette.textPrimary)
              }
              .conversationReplySpace(sentQuestion, visibleHeight: transcriptHeight)
            } else if let failure = thread.lastFailure {
              Text(failure).font(MemoraTypography.secondary).foregroundStyle(.secondary)
              Text("もう一度送る時は、下の入力欄から送ってください。")
                .font(MemoraTypography.metadata).foregroundStyle(.secondary)
            } else if thread.pendingMessageID != nil {
              Text("前の回答は中断されています。自動で再送はしません。")
                .font(MemoraTypography.secondary).foregroundStyle(.secondary)
            }
            Color.clear.frame(height: 1).id(ConversationScrollFollowing.bottomID)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(ProjectLayout.horizontalInset)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
          Color.clear.frame(height: model.bottomContentClearance)
        }
        .modifier(ConversationScrollFollowing(proxy: proxy, questionID: sentQuestion ? thread.messages.last { $0.role == .user }?.id : nil,
          isBusy: isBusy, bottomInset: model.bottomContentClearance, visibleHeight: $transcriptHeight))
        .onChange(of: isBusy) { _, busy in
          if busy { sentQuestion = true }
        }
      }
      .background(MemoraPalette.background)
      .navigationTitle(thread.title).navigationBarTitleDisplayMode(.inline)
      .memoraBackButton()
      .toolbar {
        if model.projectChatBusyIDs.contains(threadID) {
          ToolbarActionItem(usesSystemBackground: false) {
            ToolbarIconButton("回答を停止", icon: .stopFill) { model.cancelProjectChat(threadID) }
          }
        }
        ToolbarMenuActionItem {
          Menu {
            if let projectID = thread.projectID, model.space(id: projectID) != nil {
              Button("新しいチャット", icon: .squareAndPencil) {
                if let id = model.createProjectChat(projectID: projectID) { model.openProjectChat(id) }
              }
              NavigationLink("チャット履歴", value: LibraryRoute.projectChats(projectID))
            }
            Button("名前を変更", icon: .pencil) { isRenaming = true }
            Button("チャットを削除", icon: .trash, role: .destructive) { isDeleting = true }
          } label: { ToolbarMenuGlyph("その他", icon: .ellipsis) }
        }
      }
      .sheet(isPresented: $isRenaming) { ProjectChatRenameSheet(thread: thread) }
      .confirmationDialog("このチャットを削除しますか？", isPresented: $isDeleting, titleVisibility: .visible) {
        Button("削除", role: .destructive) { if model.deleteProjectChat(threadID) { dismiss() } }
        Button("やめる", role: .cancel) {}
      } message: { Text("会話だけを削除します。ファイルやフォルダは削除しません。") }
      .sheet(item: $editingTask) { task in TaskEditView(task: task) }
      .sheet(item: $viewingPhoto) { ProjectPhotoViewer(photo: $0) }
      .alert("元の資料が見つかりません", isPresented: $sourceMissing) { Button("閉じる", role: .cancel) {} }
    } else { MemoraEmptyState(illustration: .gone, title: "チャットが見つかりません") }
  }

  private func citationFileKind(_ citation: ProjectCitation) -> MemoraFileKind? {
    switch citation.target {
    case .source(let id):
      return model.source(id: id)?.fileKind
    case .document(let id):
      return model.document(id: id)?.fileKind
    case .meeting(let id):
      guard let meeting = model.meeting(id: id), meeting.source == .importFile else { return nil }
      return MemoraFileKind(fileExtension: meeting.audioURL?.pathExtension) ?? .audio
    case .task:
      return nil
    }
  }

  private func citationLabel(_ citation: ProjectCitation) -> String {
    let location = citation.photo.map { _ in "写真の文字" } ?? citation.page.map { "ページ\($0)" }
      ?? ProjectCitationLocation.playbackTime(citation.time).map { MemoraFormat.duration($0) }
    return [citation.title, citation.recordDateLabel, location].compactMap { $0 }.joined(separator: " · ")
  }

  private func open(_ citation: ProjectCitation, projectID: UUID?) {
    guard let projectID, model.projectCitationAllowed(citation, projectID: projectID, cloud: false) else {
      sourceMissing = true
      return
    }
    switch citation.target {
    case .source(let id):
      if let source = model.source(id: id) {
        if source.kind == .pdf, let page = citation.page, page > 0 {
          model.push(.projectPDF(id, page))
        } else { model.push(.projectSource(id)) }
      } else { sourceMissing = true }
    case .meeting(let id):
      if let record = model.meeting(id: id) {
        if let photo = citation.photo {
          viewingPhoto = ProjectPhoto(name: photo.name, date: record.createdAt,
            recordID: id, recordTitle: record.displayTitle)
        } else if let time = ProjectCitationLocation.playbackTime(citation.time) {
          model.push(.meetingCitation(id, time))
        } else { model.push(.transcript(id)) }
      } else { sourceMissing = true }
    case .document(let id):
      if model.document(id: id) != nil { model.push(.document(id)) } else { sourceMissing = true }
    case .task(let id):
      editingTask = model.tasks.first { $0.id == id }
      if editingTask == nil { sourceMissing = true }
    }
  }
}
