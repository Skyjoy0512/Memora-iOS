#if DEBUG
import SwiftUI

/// DEBUG-only presentation fixtures for screenshots of sheets whose real data
/// needs a large PDF, a chosen photo or an earlier history. They present the
/// production views and copy; Release builds never compile this file's body.
struct DebugUIFixturePresenter: ViewModifier {
  @Environment(MemoraModel.self) private var model
  @State private var previewPhotoEdit: PhotoEditRequest?
  @State private var previewPDFPartition: PDFSourcePartitionRequest?
  @State private var previewRecordEdit: RecordAIEdit?
  @State private var previewPageHistory: PreviewPageHistoryTarget?
  @State private var previewAnswerShare: AIAnswerShareContent?
  @State private var previewMissingPhoto = false

  func body(content: Content) -> some View {
    content
      .task(id: DebugUIPreview.requested) { applyFixture() }
      .sheet(item: $previewPhotoEdit) { request in
        PhotoEditorView(source: request.data) { _ in }
      }
      .sheet(item: $previewPDFPartition) { request in
        PDFSourcePartitionSheet(request: request)
      }
      .sheet(item: $previewRecordEdit) { request in
        RecordAIEditSheet(request: request,
          previewProposal: "## 変更案\n\n- 初回の設定を録音後へ移します。\n- 先に5人で検証してから公開日を決めます。") {}
      }
      .sheet(item: $previewPageHistory) { target in
        PageHistorySheet(documentID: target.id)
      }
      .sheet(item: $previewAnswerShare) { content in
        AIAnswerShareSheet(content: content)
      }
      .sheet(isPresented: $previewMissingPhoto) {
        ProjectPhotoViewer(photo: ProjectPhoto(name: "missing-photo.jpg",
          date: ScreenReviewSamples.referenceDate,
          recordID: ScreenReviewSamples.id(999), recordTitle: "表示できない写真"))
      }
  }

  private func applyFixture() {
    switch DebugUIPreview.requested {
    case "photo-edit-fixture":
      previewPhotoEdit = PhotoEditRequest(data: PhotoEditingExampleView.sample)
    case "pdf-partition-fixture":
      if let context = LocalImportContext(projectID: nil, in: model) {
        previewPDFPartition = PDFSourcePartitionRequest(
          url: URL(fileURLWithPath: "/private/tmp/資料（サンプル）.pdf"), context: context)
      }
    case "record-edit-fixture":
      previewRecordEdit = RecordAIEdit(meeting: SummarizedAudioSample.make(),
        field: .summary, instruction: "要点を先に、短く整理する", model: model)
    case "page-history-fixture":
      presentPageHistory()
    case "answer-share-fixture":
      let history = ScreenReviewSamples.history()
      previewAnswerShare = AIAnswerShareContent(question: history.question,
        answer: AnswerCitations.stripped(history.answer), createdAt: history.createdAt)
    case "photo-unavailable-fixture":
      previewMissingPhoto = true
    case "ask-offline-fixture":
      model.selectedTab = .askAI
      let date = ScreenReviewSamples.referenceDate
      var question = AIChatMessage(role: .user, text: "この記録の要点を教えて")
      question.createdAt = date
      var failureMessage = AIChatMessage(role: .assistant, text: "")
      failureMessage.failure = .network
      failureMessage.createdAt = date
      failureMessage.finishedAt = date
      model.aiMessages = [question, failureMessage]
    case "ask-answer-fixture":
      model.selectedTab = .askAI
      let date = ScreenReviewSamples.referenceDate
      var question = AIChatMessage(role: .user, text: "来週の打ち合わせに向けて、決まったことを整理して。")
      question.createdAt = date
      var answer = AIChatMessage(role: .assistant, text: """
      来週の打ち合わせに向けて、記録から確認できた点を整理しました。

      公開範囲は社内に限定し、来週水曜までに田中さんが最終確認します。佐藤さんは確認結果を共有します。

      決まっていないことは、決まったことと分けて残します。
      """)
      answer.createdAt = date
      answer.finishedAt = date.addingTimeInterval(2)
      answer.isAgentReply = true
      let wasReady = model.conversationPersistenceReady
      model.conversationPersistenceReady = false
      model.aiMessages = [question, answer]
      model.conversationPersistenceReady = wasReady
    default:
      break
    }
  }

  private func presentPageHistory() {
    let id = UUID(uuidString: "A8E50000-0000-4000-8000-00000000E001")!
    let revisions = [
      DocumentPageRevision(title: "画面確認のページ（サンプル）",
        markdown: "## 最初の版\n\n予算は未定です。次回の会議で確認します。",
        savedAt: ScreenReviewSamples.referenceDate.addingTimeInterval(-86_400)),
      DocumentPageRevision(title: "画面確認のページ（サンプル）",
        markdown: "## 変更した版\n\n公開日は検証結果を見て決めます。",
        savedAt: ScreenReviewSamples.referenceDate.addingTimeInterval(-3_600))
    ]
    let page = MemoraDocument(id: id, title: "画面確認のページ（サンプル）", kind: .document,
      markdown: "## 現在の内容\n\n初回の設定を録音後へ移します。", createdAt: ScreenReviewSamples.referenceDate,
      updatedAt: ScreenReviewSamples.referenceDate, isPage: true, pageRevisions: revisions)
    if let index = model.documents.firstIndex(where: { $0.id == id }) {
      model.documents[index] = page
    } else {
      model.documents.insert(page, at: 0)
    }
    previewPageHistory = PreviewPageHistoryTarget(id: id)
  }
}

private struct PreviewPageHistoryTarget: Identifiable {
  var id: UUID
}
#else
import SwiftUI

/// Release builds keep the modifier hook inert without compiling fixtures.
struct DebugUIFixturePresenter: ViewModifier {
  func body(content: Content) -> some View { content }
}
#endif
