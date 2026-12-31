import SwiftUI
import UIKit

/// Makes the files of the share sheet. Both start from the text that was
/// chosen there, so a part that was switched off cannot be in a file.
@MainActor
enum NoteShareRenderer {
  static func image(_ share: SummaryShare, tone: MemoraTone) throws -> URL {
    let renderer = ImageRenderer(content: still(NoteShareCard(share: share, tone: tone)))
    renderer.scale = 3
    guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
    return try write(data, title: share, suffix: "png")
  }

  /// One A4 page when everything fits, otherwise the ordinary document with as
  /// many pages as it needs. Nothing is cut and no letter gets smaller.
  static func pdf(_ share: SummaryShare, tone: MemoraTone) async throws -> URL {
    if let data = onePage(share, tone: tone) { return try write(data, title: share, suffix: "pdf") }
    let input = DocumentPDFRenderer.Input(title: share.title, date: [share.date, share.place].compactMap { $0 }.joined(separator: " · "),
                                          markdown: "", blocks: share.blocks, band: DocumentPDFRenderer.Band(tone: tone))
    let url = try destination(share, suffix: "pdf")
    return try await Task.detached(priority: .userInitiated) { try DocumentPDFRenderer.write(input, to: url) }.value
  }

  private static func onePage(_ share: SummaryShare, tone: MemoraTone) -> Data? {
    let paper = NoteSharePage.paper
    let natural = ImageRenderer(content: still(NoteSharePage(share: share, tone: tone).fixedSize(horizontal: false, vertical: true)))
    natural.proposedSize = ProposedViewSize(width: paper.width, height: nil)
    var height = CGFloat.infinity
    natural.render { size, _ in height = size.height }
    guard height <= paper.height else { return nil }

    let data = NSMutableData()
    var box = CGRect(origin: .zero, size: paper)
    guard let consumer = CGDataConsumer(data: data as CFMutableData), let pdf = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
    let renderer = ImageRenderer(content: still(NoteSharePage(share: share, tone: tone).frame(height: paper.height, alignment: .top)))
    renderer.proposedSize = ProposedViewSize(paper)
    renderer.render { _, draw in
      pdf.beginPDFPage(nil)
      draw(pdf)
      pdf.endPDFPage()
    }
    pdf.closePDF()
    return data.length > 0 ? data as Data : nil
  }

  /// Paper has one look, whatever the phone's text size or dark mode.
  private static func still(_ content: some View) -> some View {
    content
      .environment(\.colorScheme, .light)
      .environment(\.memoraPageScheme, .light)
      .environment(\.dynamicTypeSize, .xSmall)
      .environment(\.locale, Locale(identifier: "ja_JP"))
  }

  private static func destination(_ share: SummaryShare, suffix: String) throws -> URL {
    let cleaned = "\(share.date)_\(share.title)".components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
      .joined(separator: "-").trimmingCharacters(in: .whitespacesAndNewlines)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(cleaned.prefix(60)).\(suffix)")
    if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    return url
  }

  private static func write(_ data: Data, title share: SummaryShare, suffix: String) throws -> URL {
    let url = try destination(share, suffix: suffix)
    try data.write(to: url, options: [.atomic, .completeFileProtection])
    return url
  }
}

private extension SummaryShare {
  /// The chosen parts as a plain document, for a note longer than one page.
  var blocks: [MarkdownBlock] {
    var result: [MarkdownBlock] = []
    if let headline { result.append(.paragraph(headline)) }
    if let cover { result.append(.paragraph(SummaryViewText.lines(cover).joined(separator: "\n"))) }
    if let overview { result += MarkdownBlockParser.blocks(for: overview) }
    func add(_ title: String, _ lines: [Line]) {
      guard !lines.isEmpty else { return }
      result.append(.heading(level: 2, text: title))
      for line in lines {
        result.append(.bullet(level: 0, marker: .dot, text: line.text))
        result += ((line.view.map(SummaryViewText.lines) ?? []) + line.details).map { .bullet(level: 1, marker: .dot, text: $0) }
      }
    }
    add("変わったこと", views.map { Line(text: $0.title, details: SummaryViewText.lines($0)) })
    add("決まったこと", decisions)
    add("宿題", tasks)
    add("まだ決まっていないこと", open)
    add("話したこと", topics)
    add("出てきた数と日", figures.map { Line(text: "\($0.label)：\($0.value)") })
    add("まだ聞いていないこと", askNext)
    add("自分のメモ", internalNotes)
    return result
  }
}
