import SwiftUI

/// One stored exchange: the question, the answer that was given, and what
/// produced it. Asking it again is a separate choice, so opening a history
/// entry never sends anything.
struct AIHistoryDetailView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var entry: AIConversationEntry
  var ask: (String) -> Void
  /// Opens this exchange as the conversation, to follow up on it.
  var continueConversation: ((AIConversationEntry) -> Void)?
  var openProjectAction: ((UUID) -> Void)?

  var body: some View {
    let entry = model.aiHistory.first { $0.id == self.entry.id } ?? self.entry
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("質問")
            .font(MemoraTypography.metadata.weight(.semibold))
            .foregroundStyle(MemoraPalette.textSecondary)
          Text(entry.question)
            .font(MemoraTypography.body.weight(.semibold))
            .textSelection(.enabled)
        }

        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          Text("回答")
            .font(MemoraTypography.metadata.weight(.semibold))
            .foregroundStyle(MemoraPalette.textSecondary)
          AIResponseText(text: entry.answer, animates: false, restoredSnapshot: entry.generatedUI) {
            model.saveJSONRenderHistorySnapshot($0, entryID: entry.id)
          }
            .frame(maxWidth: .infinity, alignment: .leading)
          AIResponseActionBar(text: entry.generatedUI.map { NativeAIInterface.response(entry.answer).markdown + "\n\n" + $0.text } ?? entry.answer, retry: {})
        }

        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          detailRow("対象", entry.scopeLabel)
          detailRow("使ったAI", engineLabel)
          detailRow("日時", MemoraFormat.dateTime(entry.createdAt))
        }
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)

        if !(entry.sourceCitations ?? []).isEmpty || !(entry.attachmentCitations ?? []).isEmpty {
          DisclosureGroup("出典") {
            SourceCitationList(citations: entry.sourceCitations ?? [])
            AttachmentCitationList(citations: entry.attachmentCitations ?? [])
          }
        }
        if let attachment = entry.attachment?.resolve() {
          ForEach(attachment.files) { file in
            NavigationLink(file.name) { ConversationAttachmentView(file: file) }.frame(minHeight: MemoraSpacing.touchTarget)
          }
        }

        if let id = entry.webResearchReportID, model.webResearch(id: id) != nil {
          NavigationLink("出典・フォルダへの保存") { WebResearchDetailView(reportID: id, openProjectAction: openProjectAction) }
            .frame(minHeight: MemoraSpacing.touchTarget)
        }
        if let continueConversation {
          Button {
            dismiss()
            continueConversation(entry)
          } label: {
            Label("この会話の続きから", icon: .bubbleLeftAndBubbleRight)
              .font(MemoraTypography.body.weight(.medium))
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle())
        }

        Button {
          dismiss()
          ask(entry.question)
        } label: {
          Label("もう一度聞く", icon: .arrowClockwise)
            .font(MemoraTypography.body.weight(.medium))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary))
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(MemoraSpacing.screen)
      .frame(maxWidth: .infinity)
    }
    .background(MemoraPalette.background)
    .navigationTitle("チャット履歴")
    .navigationBarTitleDisplayMode(.inline)
  }

  /// What really answered, recorded with the entry rather than read from
  /// today's settings.
  private var engineLabel: String {
    guard let engine = entry.engineLabel else { return "記録なし" }
    guard let model = entry.modelLabel else { return engine }
    return "\(engine) · \(model)"
  }

  private func detailRow(_ title: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text(title)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(value)
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(title): \(value)")
  }
}
