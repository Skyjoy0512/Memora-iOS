#if DEBUG
import Foundation

/// Fixed DEBUG-only files for reviewing file-type icons in the Library, a
/// folder, artifacts and the Ask AI composer. No content is sent or processed.
enum FileIconReviewSamples {
  static let folderID = id(1)
  static let referenceDate: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    return calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 10))!
  }()

  static func id(_ value: Int) -> UUID {
    UUID(uuidString: "A8F30000-0000-4000-8000-" + String(format: "%012X", value))!
  }

  static let folder = MemoraSpace(id: folderID, name: "ファイルの見本（サンプル）",
    symbol: "folder.folder", sortOrder: 0, createdAt: referenceDate, updatedAt: referenceDate,
    tone: MemoraTone.sora.rawValue)

  private struct SourceSpec {
    var id: Int
    var title: String
    var kind: ProjectSource.Kind
    var file: String
  }

  private static let sourceSpecs = [
    SourceSpec(id: 11, title: "売上表（サンプル）.xlsx", kind: .document, file: "review-sales.xlsx"),
    SourceSpec(id: 12, title: "提案書（サンプル）.pdf", kind: .pdf, file: "review-proposal.pdf"),
    SourceSpec(id: 13, title: "メモ（サンプル）.txt", kind: .document, file: "review-notes.txt"),
    SourceSpec(id: 14, title: "会議の録音（サンプル）.m4a", kind: .audio, file: "review-audio.m4a")
  ]

  static let sources: [ProjectSource] = sourceSpecs.enumerated().map { offset, spec in
    let date = referenceDate.addingTimeInterval(-Double(offset) * 600)
    return ProjectSource(id: id(spec.id), projectID: folderID, kind: spec.kind,
      title: spec.title, localFileReference: spec.file, createdAt: date, updatedAt: date,
      processingStatus: .ready, summary: "ファイルの見本です。")
  }

  private struct DocumentSpec {
    var id: Int
    var title: String
    var kind: MemoraDocumentKind
    var file: String
    var format: String
  }

  private static let documentSpecs = [
    DocumentSpec(id: 21, title: "見積書（サンプル）.xlsx", kind: .document,
                 file: "review-estimate.xlsx", format: "xlsx"),
    DocumentSpec(id: 22, title: "説明資料（サンプル）.pdf", kind: .document,
                 file: "review-handout.pdf", format: "pdf"),
    DocumentSpec(id: 23, title: "議事録（サンプル）.txt", kind: .document,
                 file: "review-minutes.txt", format: "txt"),
    DocumentSpec(id: 24, title: "発表スライド（サンプル）.pptx", kind: .slides,
                 file: "review-deck.pptx", format: "pptx")
  ]

  static let documents: [MemoraDocument] = documentSpecs.enumerated().map { offset, spec in
    let date = referenceDate.addingTimeInterval(-Double(offset) * 600)
    return MemoraDocument(id: id(spec.id), title: spec.title, kind: spec.kind,
      slides: spec.kind == .slides ? [DocumentSlide(title: "ファイルの見本", bullets: [])] : [],
      spaceID: folderID, createdAt: date, updatedAt: date,
      artifactFileReference: spec.file, artifactFormat: spec.format)
  }

  static let sourceIDs = Set(sources.map(\.id))
  static let documentIDs = Set(documents.map(\.id))
  static let listIDs = sourceIDs.union(documentIDs)
}
#endif
