import SwiftUI
import UIKit

/// One stored exchange opened as a conversation: the questions, the answers
/// that were given and the records they rested on. Continuing is the normal
/// composer below; asking again is a separate choice in the menu.
struct AIHistoryDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var entry: AIConversationEntry
  var ask: (String) -> Void
  var openProjectAction: ((UUID) -> Void)?
  @State private var showsInfo = false
  @State private var sharingText: AIAnswerTextPresentation?
  @State private var reportToOpen: UUID?
  @State private var handoff = AskAIHandoffCard.Store.shared
  private static let bottomID = "memora-ai-history-bottom"

  var body: some View {
    let live = model.aiHistory.first { $0.id == self.entry.id } ?? self.entry
    let exchanges = relatedEntries(to: live)
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
            if let first = exchanges.first {
              Text(dayTime(first.createdAt))
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .memoraEnter()
            }
            ForEach(exchanges) { exchange in
              exchangeView(exchange)
            }
            continueHint
              .memoraEnter()
            Color.clear.frame(height: 1).id(Self.bottomID)
          }
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.top, MemoraSpacing.md)
          .padding(.bottom, MemoraSpacing.xxl)
          .frame(maxWidth: .infinity)
        }
        .tracksRootTabScroll()
        .safeAreaInset(edge: .bottom, spacing: 0) {
          Color.clear.frame(height: model.bottomContentClearance)
        }
        // A saved conversation opens at its last exchange; nothing is added
        // below it for the composer, so the end has no large blank space.
        .onAppear {
          Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            proxy.scrollTo(Self.bottomID, anchor: .bottom)
          }
        }
      }
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      topBar(exchanges)
        .background { MemoraHeaderCover() }
    }
    .toolbar(.hidden, for: .navigationBar)
    .onChange(of: handoff.continuedHistoryEntryID) { _, id in
      guard id == entry.id else { return }
      handoff.continuedHistoryEntryID = nil
      dismiss()
    }
    .alert("この会話について", isPresented: $showsInfo) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("対象: \(live.scopeLabel)\n使ったAI: \(engineLabel(live))\n日時: \(MemoraFormat.dateTime(live.createdAt))")
    }
    .sheet(item: $sharingText) { presentation in ActivityView(items: [presentation.text]) }
    .sheet(isPresented: Binding(get: { reportToOpen != nil }, set: { if !$0 { reportToOpen = nil } })) {
      if let id = reportToOpen {
        NavigationStack {
          WebResearchDetailView(reportID: id, openProjectAction: { projectID in
            reportToOpen = nil
            dismiss()
            openProjectAction?(projectID)
          })
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
              ToolbarIconButton("閉じる", icon: .xmark) { reportToOpen = nil }
            }
          }
        }
      }
    }
  }

  private func topBar(_ exchanges: [AIConversationEntry]) -> some View {
    let titleInset = MemoraSpacing.touchTarget * 2 + MemoraSpacing.sm
    return ZStack {
      Text(conversationTitle)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.horizontal, titleInset)
        .accessibilityAddTraits(.isHeader)
      HStack(spacing: MemoraSpacing.sm) {
        glassSurface {
          Button {
            InteractionFeedback.shared.send(.tap)
            dismiss()
          } label: {
            ToolbarIconGlyph(icon: .chevronLeft)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("戻る")
        }
        Spacer(minLength: MemoraSpacing.touchTarget)
        glassSurface {
          Button {
            InteractionFeedback.shared.send(.tap)
            dismiss()
            model.startNewAIChat()
          } label: {
            ToolbarIconGlyph(icon: .squareAndPencil)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("新しいチャット")
        }
        glassSurface {
          Menu {
            Button("もう一度聞く", icon: .arrowClockwise) {
              dismiss()
              ask(entry.question)
            }
            Button("コピー", icon: .docOnDoc) {
              UIPasteboard.general.string = exportText(entry)
              InteractionFeedback.shared.send(.success)
            }
            Button("共有", icon: .squareAndArrowUp) {
              let value = exportText(entry)
              guard !value.isEmpty else { return }
              sharingText = AIAnswerTextPresentation(text: value)
            }
            Button("この会話について", icon: .infoCircle) {
              showsInfo = true
            }
            if let id = entry.webResearchReportID, model.webResearch(id: id) != nil {
              Divider()
              Button("出典・フォルダへの保存", icon: .gCircle) { reportToOpen = id }
            }
          } label: {
            ToolbarIconGlyph(icon: .ellipsis)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("その他")
        }
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .padding(.bottom, MemoraSpacing.xs)
  }

  private func glassSurface<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    content()
      .memoraGlass(in: Circle(), interactive: true, backed: false)
  }

  private var continueHint: some View {
    HStack(spacing: MemoraSpacing.md) {
      Rectangle().fill(MemoraPalette.border).frame(height: 1)
      Text("ここから続きを聞けます")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize()
      Rectangle().fill(MemoraPalette.border).frame(height: 1)
    }
    .padding(.top, MemoraSpacing.md)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("ここから続きを聞けます")
  }

  @ViewBuilder
  private func exchangeView(_ exchange: AIConversationEntry) -> some View {
    let report = exchange.webResearchReportID.flatMap { model.webResearch(id: $0) }
    let sent = report.map { webSources($0) } ?? []
    let records = exchange.episode?.recordIDs.compactMap { model.meeting(id: $0) } ?? []
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      AIUserMessageView(
        text: exchange.question,
        attachmentName: exchange.attachment?.resolve()?.displayName
      )
      if exchange.wasStopped == true, exchange.answer != "ここで止めました" {
        Text("ここで止めました")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      if !exchange.answer.isEmpty {
        AIResponseText(text: exchange.answer, animates: false,
          markdownTransform: { markdown in
            let linked = sent.isEmpty ? markdown : WebResearchContext.markdownLinked(markdown, sent: sent)
            return linked
          },
          restoredSnapshot: exchange.generatedUI,
          onSnapshot: { model.saveJSONRenderHistorySnapshot($0, entryID: exchange.id) }
        )
        .tint(MemoraPalette.textSecondary)
        .environment(\.openURL, OpenURLAction { url in
          if url.scheme == WebResearchContext.citationScheme {
            guard let source = WebResearchContext.source(for: url, sent: sent) else { return .discarded }
            openURL(source.url)
            return .handled
          }
          return .systemAction
        })
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      if !sent.isEmpty || !records.isEmpty {
        AIAnswerSourceViews.SourceCard {
          ForEach(Array(sent.enumerated()), id: \.element.id) { index, source in
            Button {
              InteractionFeedback.shared.send(.tap)
              openURL(source.url)
            } label: {
              AIAnswerSourceViews.WebRow(source: source, number: sent.count > 1 ? index + 1 : 1)
            }
            .buttonStyle(MemoraRowButtonStyle())
            .accessibilityLabel("\(source.title)、\(source.url.host ?? "Web")")
            .accessibilityHint("元のページを開きます")
            if index < sent.count - 1 || !records.isEmpty { MemoraRowDivider(trailingInset: MemoraSpacing.lg) }
          }
          ForEach(Array(records.enumerated()), id: \.element.id) { index, meeting in
            NavigationLink {
              MeetingDetailView(meetingID: meeting.id)
            } label: {
              AIAnswerSourceViews.RecordRow(
                title: meeting.displayTitle,
                dateText: "\(AIAnswerSourceViews.stamp(meeting.createdAt)) の発言",
                fileKind: meeting.source == .importFile ? .audio : nil,
                titleFont: MemoraTypography.rowTitle
              )
            }
            .buttonStyle(MemoraRowButtonStyle())
            .accessibilityLabel("\(meeting.displayTitle)、\(AIAnswerSourceViews.stamp(meeting.createdAt)) の発言")
            .accessibilityHint("記録を開きます")
            if index < records.count - 1 { MemoraRowDivider(trailingInset: MemoraSpacing.lg) }
          }
        }
        .memoraEnter()
      }
      if !(exchange.sourceCitations ?? []).isEmpty || !(exchange.attachmentCitations ?? []).isEmpty {
        DisclosureGroup("出典") {
          SourceCitationList(citations: exchange.sourceCitations ?? [])
          AttachmentCitationList(citations: exchange.attachmentCitations ?? [])
        }
        .font(MemoraTypography.metadata)
      }
      if let attachment = exchange.attachment?.resolve() {
        ForEach(attachment.files) { file in
          NavigationLink(file.name) { ConversationAttachmentView(file: file, isSheetRoot: false) }
            .font(MemoraTypography.secondary)
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func relatedEntries(to entry: AIConversationEntry) -> [AIConversationEntry] {
    guard let session = entry.episode?.sessionID else { return [entry] }
    let workspace = entry.episode?.workspaceID
    let related = model.aiHistory.filter {
      $0.episode?.sessionID == session && $0.episode?.workspaceID == workspace
    }
    let result = related.sorted { $0.createdAt < $1.createdAt }
    return result.isEmpty ? [entry] : result
  }

  private func webSources(_ report: WebResearchReport) -> [WebResearchSource] {
    let sent = report.sources.filter { report.sentSourceIDs?.contains($0.id) == true }
    if !sent.isEmpty { return sent }
    if report.isChatSearch == true { return report.sources }
    return []
  }

  private var conversationTitle: String {
    let topic = entry.episode?.topic ?? entry.question
    let cleaned = topic
      .replacingOccurrences(of: "\n", with: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedQuestion = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "？?。."))
    guard !trimmedQuestion.isEmpty else { return "チャット" }
    return trimmedQuestion.count <= 22 ? trimmedQuestion : String(trimmedQuestion.prefix(22)) + "…"
  }

  private func dayTime(_ date: Date) -> String {
    let calendar = Calendar.current
    let time = MemoraFormat.meetingTime(date)
    if calendar.isDateInToday(date) { return "今日 \(time)" }
    if calendar.isDateInYesterday(date) { return "昨日 \(time)" }
    return "\(MemoraFormat.dueDate(date)) \(time)"
  }

  private func engineLabel(_ entry: AIConversationEntry) -> String {
    guard let engine = entry.engineLabel else { return "記録なし" }
    guard let modelLabel = entry.modelLabel else { return engine }
    return "\(engine) · \(modelLabel)"
  }

  private func exportText(_ entry: AIConversationEntry) -> String {
    let answer = entry.generatedUI.map {
      NativeAIInterface.response(entry.answer).markdown + "\n\n" + $0.text
    } ?? entry.answer
    return answer
  }
}
