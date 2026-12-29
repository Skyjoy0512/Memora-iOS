import Foundation
import CoreGraphics
import CoreText

// Core Text lays out and writes on the worker, without a full-document bitmap or main-thread view tree.
enum DocumentPDFRenderer {
  struct Input: Sendable {
    var title: String
    var date: String
    var markdown: String
    // Explicit blocks preserve record sections without interpreting their text as markdown headings.
    var blocks: [MarkdownBlock]? = nil
    /// The folder's colour behind the title of the first page.
    var band: Band? = nil
  }

  /// Plain numbers, so the PDF code stays free of SwiftUI. Red, green, blue 0...1.
  struct Band: Sendable, Equatable {
    var surface: [CGFloat]
    var text: [CGFloat]
    var quiet: [CGFloat]

    static func color(_ rgb: [CGFloat]) -> CGColor {
      guard rgb.count == 3 else { return CGColor(gray: 0.08, alpha: 1) }
      return CGColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
    }
  }

  static func write(_ input: Input, to url: URL,
                    onProgress: @Sendable (DocumentPDFProgress) -> Void = { _ in }) throws -> URL {
    var output = try DocumentPDFFile(url: url)
    var committed = false
    defer { if !committed { output.discard() } }
    try Task.checkCancellation()
    onProgress(.preparing)
    var builder = DocumentPDFLayout.Builder()
    try builder.appendTitle(input.title, date: input.date, band: input.band)
    try builder.append(input.blocks ?? MarkdownBlockParser.blocks(for: input.markdown))
    try Task.checkCancellation()
    try render(builder.pages, band: input.band, bandBottom: builder.bandBottom,
               to: output.stagingURL, onProgress: onProgress)
    try output.commit(expectedPages: builder.pages.count)
    committed = true
    return output.url
  }

  private static func render(_ pages: [DocumentPDFLayout.Page], band: Band?, bandBottom: CGFloat?, to url: URL,
                             onProgress: @Sendable (DocumentPDFProgress) -> Void) throws {
    var box = CGRect(origin: .zero, size: DocumentPDFLayout.pageSize)
    guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { throw DocumentPDFError.writeFailed }
    defer { pdf.closePDF() }
    onProgress(.writing(completed: 0, total: pages.count))
    for (index, page) in pages.enumerated() {
      try Task.checkCancellation()
      pdf.beginPDFPage(nil)
      pdf.setFillColor(CGColor(gray: 1, alpha: 1))
      pdf.fill(box)
      if index == 0, let band, let bandBottom {
        pdf.setFillColor(Band.color(band.surface))
        pdf.fill(CGRect(x: 0, y: box.height - bandBottom, width: box.width, height: bandBottom))
        let markWidth: CGFloat = 44
        pdf.saveGState()
        pdf.setFillColor(Band.color(band.text))
        // The pen path is authored for y growing down.
        let markHeight = markWidth * MemoraMarkPath.compactSize.height / MemoraMarkPath.compactSize.width
        pdf.translateBy(x: box.width - DocumentPDFLayout.margin - markWidth,
                        y: box.height - bandBottom + 18 + markHeight)
        pdf.scaleBy(x: 1, y: -1)
        pdf.addPath(MemoraHandPath.cgPath(MemoraMarkPath.compact, scale: markWidth / MemoraMarkPath.compactSize.width))
        pdf.fillPath()
        pdf.restoreGState()
      } else if index == 0 {
        // PDF y grows upward, while the pen path is authored for y growing down.
        pdf.saveGState()
        pdf.setStrokeColor(CGColor(gray: 0.11, alpha: 1))
        pdf.setLineWidth(2)
        pdf.setLineCap(.round)
        pdf.setLineJoin(.round)
        pdf.translateBy(x: DocumentPDFLayout.margin, y: box.height - 114)
        pdf.scaleBy(x: 1, y: -1)
        pdf.addPath(MemoraSignatureLine.cgPath(width: 250, loopScale: 0.62))
        pdf.strokePath()
        pdf.restoreGState()
      }
      pdf.setFillColor(CGColor(gray: 0.95, alpha: 1))
      for rect in page.fills { pdf.fill(flipped(rect)) }
      pdf.setStrokeColor(CGColor(gray: 0.72, alpha: 1))
      pdf.setLineWidth(0.5)
      for rect in page.borders {
        if rect.height == 0 {
          pdf.move(to: CGPoint(x: rect.minX, y: box.height - rect.minY))
          pdf.addLine(to: CGPoint(x: rect.maxX, y: box.height - rect.minY))
          pdf.strokePath()
        } else { pdf.stroke(flipped(rect)) }
      }
      for placement in page.text {
        pdf.textMatrix = .identity
        pdf.textPosition = CGPoint(x: placement.x, y: box.height - placement.top - placement.line.ascent)
        CTLineDraw(placement.line.glyphs, pdf)
        drawInlineAnnotations(placement, in: pdf)
      }
      let footer = CTLineCreateWithAttributedString(DocumentPDFLayout.styled("Memora · \(index + 1) / \(pages.count)", size: 9, bold: false))
      let width = CTLineGetTypographicBounds(footer, nil, nil, nil)
      let markWidth: CGFloat = 18
      let markGap: CGFloat = 4
      let groupWidth = markWidth + markGap + width
      let groupX = (box.width - groupWidth) / 2
      pdf.setFillColor(CGColor(gray: 0.11, alpha: 1))
      pdf.saveGState()
      // The pen path is authored for y growing down.
      pdf.translateBy(x: groupX,
                      y: 17 + markWidth * MemoraMarkPath.compactSize.height / MemoraMarkPath.compactSize.width)
      pdf.scaleBy(x: 1, y: -1)
      pdf.addPath(MemoraHandPath.cgPath(MemoraMarkPath.compact, scale: markWidth / MemoraMarkPath.compactSize.width))
      pdf.fillPath()
      pdf.restoreGState()
      pdf.textPosition = CGPoint(x: groupX + markWidth + markGap, y: 23)
      CTLineDraw(footer, pdf)
      pdf.endPDFPage()
      if (index + 1).isMultiple(of: max(1, pages.count / 100)) || index + 1 == pages.count {
        onProgress(.writing(completed: index + 1, total: pages.count))
      }
    }
    try Task.checkCancellation()
  }

  private static func flipped(_ rect: CGRect) -> CGRect {
    CGRect(x: rect.minX, y: DocumentPDFLayout.pageSize.height - rect.maxY, width: rect.width, height: rect.height)
  }

  private static func drawInlineAnnotations(_ placement: DocumentPDFLayout.Text, in pdf: CGContext) {
    let line = placement.line.glyphs
    let baseline = DocumentPDFLayout.pageSize.height - placement.top - placement.line.ascent
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
      let attributes = CTRunGetAttributes(run) as NSDictionary
      let range = CTRunGetStringRange(run)
      let start = CTLineGetOffsetForStringIndex(line, range.location, nil)
      let end = CTLineGetOffsetForStringIndex(line, range.location + range.length, nil)
      let left = placement.x + min(start, end), width = abs(end - start)
      if let url = attributes["MemoraPDFURL"] as? URL {
        var ascent: CGFloat = 0, descent: CGFloat = 0
        _ = CTRunGetTypographicBounds(run, CFRange(location: 0, length: 0), &ascent, &descent, nil)
        pdf.setURL(url as CFURL, for: CGRect(x: left, y: baseline - descent, width: width, height: ascent + descent))
      }
      if attributes["MemoraPDFStrike"] as? Bool == true {
        pdf.setStrokeColor(CGColor(gray: 0.2, alpha: 1))
        pdf.setLineWidth(0.6)
        pdf.move(to: CGPoint(x: left, y: baseline + placement.line.ascent * 0.35))
        pdf.addLine(to: CGPoint(x: left + width, y: baseline + placement.line.ascent * 0.35))
        pdf.strokePath()
      }
    }
  }
}
