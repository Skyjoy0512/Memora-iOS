import CoreGraphics
import Foundation
import PDFKit
import AppKit

@main
struct PresentationLayoutChecks {
  @MainActor static func main() async throws {
    setbuf(stdout, nil)
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    precondition(SlideArchetype.allCases.count == 65)
    precondition(Set(SlideArchetype.allCases.map(\.upstreamID)).count == 65)
    let legacy = Data(#"{"id":"11111111-1111-1111-1111-111111111111","title":"旧資料","bullets":["元の要点"],"notes":"発表者ノート"}"#.utf8)
    let old = try JSONDecoder().decode(DocumentSlide.self, from: legacy)
    precondition(old.composition == nil && SlidePageLayout.pages(for: old).first?.elements == nil)
    try PresentationPlanningChecks.run()
    try await PresentationRevisionChecks.run()
    var failures = 0
    var signatures = Set<[PresentationElement]>()
    for layout in SlideArchetype.allCases {
      let slide = PresentationExample.slide(layout)
      let issues = PresentationValidator.issues(for: slide)
      let errors = issues.filter(\.isError)
      if !errors.isEmpty {
        print("FAIL \(layout.rawValue): " + errors.map { "\($0.code) \($0.elementID ?? -1) \($0.message)" }.joined(separator: "; "))
        failures += 1
        continue
      }
      let elements = PresentationLayoutEngine.elements(for: slide)
      precondition(!elements.isEmpty)
      signatures.insert(elements)
      precondition(elements == PresentationLayoutEngine.elements(for: slide), "Non-deterministic geometry")
      let restored = try JSONDecoder().decode(DocumentSlide.self, from: JSONEncoder().encode(slide))
      precondition(slide == restored)
      var document = MemoraDocument(title: "検証 \(layout.rawValue)", kind: .slides, slides: [slide])
      precondition(document.editing(title: document.title, body: "# 破壊するアウトライン") == nil)
      let pptx = PPTXWriter.data(for: document)
      precondition(pptx == PPTXWriter.data(for: document))
      try pptx.write(to: output.appendingPathComponent(layout.rawValue + ".pptx"))
      let pdfURL = output.appendingPathComponent(layout.rawValue + ".pdf")
      var box = CGRect(x: 0, y: 0, width: 960, height: 540)
      let context = CGContext(pdfURL as CFURL, mediaBox: &box, nil)!
      context.beginPDFPage(nil)
      context.setFillColor(PresentationDrawing.color("FFFFFF")); context.fill(box)
      context.translateBy(x: 0, y: 540); context.scaleBy(x: 1, y: -1)
      PresentationDrawing.draw(elements, in: context)
      context.endPDFPage(); context.closePDF()
      let pdf = PDFDocument(url: pdfURL)!
      precondition(pdf.pageCount == 1 && (pdf.string ?? "").contains("判断"), "Japanese PDF text missing")
      let thumbnail = pdf.page(at: 0)!.thumbnail(of: NSSize(width: 960, height: 540), for: .mediaBox)
      let png = NSBitmapImageRep(data: thumbnail.tiffRepresentation!)!.representation(using: .png, properties: [:])!
      try png.write(to: output.appendingPathComponent(layout.rawValue + ".png"))
      let json = try JSONEncoder().encode(document)
      let restoredDocument = try JSONDecoder().decode(MemoraDocument.self, from: json)
      precondition(restoredDocument == document)
      document.slides[0].title = "編集後も数値と出典を保持"
      precondition(!PPTXWriter.data(for: document).isEmpty)
      // Empty payload must fail, never turn into a normal-looking bullet deck.
      let empty = DocumentSlide(title: "入力なし", bullets: [], composition: .init(layout: layout))
      if layout.input != .title { precondition(!PresentationValidator.inputIssues(for: empty).isEmpty) }
      print("PASS \(layout.rawValue) \(layout.upstreamID): model, geometry, PDF text, PPTX, roundtrip, edit, empty")
    }
    // Negative controls prove overflow, table shape, arithmetic and bounds checks fire.
    var invalid = PresentationExample.slide(.m08)
    invalid.composition?.chart?.series[0].values[3] = 120
    precondition(PresentationValidator.inputIssues(for: invalid).contains { $0.message.contains("着地") })
    invalid = PresentationExample.slide(.b09)
    invalid.composition?.table?.rows[0] = ["不正"]
    precondition(!PresentationValidator.inputIssues(for: invalid).isEmpty)
    invalid = PresentationExample.slide(.b01)
    invalid.title = String(repeating: "長い見出し", count: 28)
    precondition(PresentationValidator.issues(for: invalid).contains { $0.code == "overflow" })
    invalid = PresentationExample.slide(.m34)
    invalid.composition?.schedule?.entries[0].end = Int.max
    precondition(!PresentationValidator.inputIssues(for: invalid).isEmpty)
    _ = PresentationLayoutEngine.elements(for: invalid)
    invalid = PresentationExample.slide(.m06)
    invalid.composition?.chart?.series[0].values[0] = -1
    precondition(!PresentationValidator.inputIssues(for: invalid).isEmpty)
    let validInput: [String: Any] = ["title": "確認した課題を解決する", "bullets": [String](), "layout": "b26",
      "content_json": #"{"items":[{"heading":"現状","body":"次の作業"}],"sources":[{"title":"会議","locator":"資料1"}]}"#]
    let parsed = try PresentationToolInput.slide(validInput)
    precondition(parsed.composition?.layout == .b26 && parsed.composition?.items?.count == 1)
    for raw in ["{}", #"{"unknown":"data"}"#, #"{"layout":"b01"}"#] {
      var bad = validInput; bad["content_json"] = raw
      do { _ = try PresentationToolInput.slide(bad); preconditionFailure("Invalid input accepted") } catch {}
    }
    let numbered = PresentationLayoutEngine.elements(for: PresentationExample.slide(.m01), pageNumber: 7)
    precondition(numbered.contains { $0.text == "7" && $0.fontSize == 12 })
    precondition(PresentationValidator.issues(for: PresentationExample.slide(.m01), pageNumber: 1_000_000).contains { $0.code == "overflow" })
    let cover = PresentationLayoutEngine.elements(for: PresentationExample.slide(.b01), pageNumber: 7)
    precondition(!cover.contains { $0.text == "7" && $0.fontSize == 12 })
    let ascending = PresentationElement(id: 0, kind: .line, x: 20, y: 30, width: 100, height: 20,
      points: [.init(x: 20, y: 50), .init(x: 120, y: 30)])
    let lineXML = PresentationOOXML.shapes([ascending])
    precondition(lineXML.contains("p:cxnSp") && lineXML.contains("flipV=\"1\""))
    let evidence = PresentationContextBuilder.build(
      request: PresentationContextRequest(purpose: "検証", audience: "経営会議",
        decisionRequired: "承認", query: "売上"),
      sources: [.init(id: "record:a", kind: .record, title: "会議", text: "売上は 100 万円。",
        date: Date(timeIntervalSince1970: 1_700_000_000), permission: .allowed)],
      characterBudget: 4_000)
    var evidenced = MemoraDocument(title: "根拠付き", kind: .slides, slides: [PresentationExample.slide(.b01)])
    evidenced.presentationEvidence = evidence
    let evidenceData = try JSONEncoder().encode(evidenced)
    let evidenceDecoded = try JSONDecoder().decode(MemoraDocument.self, from: evidenceData)
    precondition(evidenceDecoded == evidenced)
    var unsupported = PresentationExample.slide(.m03)
    unsupported.composition?.metrics = [.init(label: "売上", value: 999, unit: "万円")]
    evidenced.slides = [unsupported]
    precondition(PresentationValidator.issues(for: evidenced).contains { $0.code == "evidenceNumber" })
    evidenced.slides[0].composition?.metrics?[0].value = 100
    precondition(!PresentationValidator.issues(for: evidenced).contains { $0.code == "evidenceNumber" })
    var ranked = PresentationExample.slide(.b17)
    ranked.composition?.chart?.categories = ["減少", "増加"]
    ranked.composition?.chart?.series = [.init(name: "増減", values: [-10, 20])]
    let signed = PresentationLayoutEngine.elements(for: ranked)
    let negative = signed.first { $0.kind == .rectangle && $0.fill == PresentationTheme.contrast }!
    let positive = signed.first { $0.kind == .rectangle && $0.fill == PresentationTheme.accent }!
    precondition(abs(negative.maxX - positive.x) < 0.01 && abs(negative.width * 2 - positive.width) < 0.01)
    ranked.composition?.chart?.series.append(.init(name: "隠れてしまう系列", values: [1, 2]))
    precondition(!PresentationValidator.inputIssues(for: ranked).isEmpty)
    var proportional = PresentationExample.slide(.b22)
    proportional.composition?.metrics?[0].value = 0
    let proportionalDeck = MemoraDocument(title: "ゼロを含む比較", kind: .slides, slides: [proportional])
    try PresentationExportCheck.validate(proportionalDeck)
    let proportionalPage = SlidePageLayout.pages(for: proportionalDeck)[0]
    precondition(proportionalPage.elements?.filter { $0.kind == .ellipse }.count == 1)
    precondition(proportionalPage.elements?.contains { $0.text == "0%" } == true)
    precondition(proportionalPage.readingText?.contains { $0.contains("指標1: 0%") } == true)
    let proportionalShapes = PresentationOOXML.shapes(proportionalPage.elements ?? [])
    precondition(proportionalShapes.contains(">0%</a:t>"))
    proportional.composition?.metrics?[1].value = 0
    let allZeroDeck = MemoraDocument(title: "全項目がゼロの比較", kind: .slides, slides: [proportional])
    try PresentationExportCheck.validate(allZeroDeck)
    let allZeroPage = SlidePageLayout.pages(for: allZeroDeck)[0]
    precondition(allZeroPage.elements?.contains { $0.kind == .ellipse } == false)
    precondition(allZeroPage.elements?.filter { $0.text == "0%" }.count == 2)
    var bridge = PresentationExample.slide(.m08)
    bridge.composition?.layout = .m07
    bridge.composition?.chart?.series[0].values[3] = 999
    precondition(PresentationValidator.inputIssues(for: bridge).contains { $0.message.contains("着地") })
    let longOutline = DocumentSlide(title: "長い要点", bullets: (0..<20).map { "要点\($0)" })
    let mixed = MemoraDocument(title: "ページ番号", kind: .slides, slides: [longOutline, PresentationExample.slide(.m01)])
    let mixedPages = SlidePageLayout.pages(for: mixed)
    precondition(mixedPages.count > 2)
    precondition(mixedPages.last!.elements!.contains { $0.text == String(mixedPages.count) && $0.fontSize == 12 })
    let legacyDocument = Data(#"{"id":"11111111-1111-1111-1111-111111111111","title":"旧資料","kind":"slides","markdown":"","slides":[],"createdAt":0,"updatedAt":0}"#.utf8)
    let legacyDecoded = try JSONDecoder().decode(MemoraDocument.self, from: legacyDocument)
    precondition(legacyDecoded.presentationEvidence == nil)
    let first = PresentationExample.slide(.m03)
    var conflicting = first; conflicting.id = UUID(); conflicting.composition?.metrics?[0].value = 99
    let conflictDocument = MemoraDocument(title: "出典内の不整合", kind: .slides, slides: [first, conflicting])
    precondition(PresentationValidator.issues(for: conflictDocument).contains { $0.code == "numberConflict" })
    for layout in [SlideArchetype.b07, .b09, .m11, .m18] {
      let slide = PresentationExample.slide(layout)
      let deck = MemoraDocument(title: "表の規格 \(layout.rawValue)", kind: .slides, slides: [slide])
      let page = SlidePageLayout.pages(for: deck)[0]
      let body = PresentationOOXML.pageBody(for: page)
      precondition(body.contains("<p:graphicFrame>"), "Native table missing for \(layout.rawValue)")
      guard let frameStart = body.range(of: "<p:graphicFrame>") else { preconditionFailure() }
      let frameXML = String(body[frameStart.lowerBound...])
      precondition(frameXML.contains("<p:xfrm><a:off"), "graphicFrame must use p:xfrm for \(layout.rawValue)")
      precondition(!frameXML.contains("<p:graphicFrame><p:nvGraphicFramePr>") || !frameXML.contains("<a:xfrm>"),
        "graphicFrame contains a:xfrm instead of p:xfrm")
      precondition(body.contains("<a:tcPr marL=\"91440\" marR=\"91440\" marT=\"45720\" marB=\"45720\" anchor=\"ctr\">"),
        "tcPr margins must be attributes for \(layout.rawValue)")
      precondition(!body.contains("<a:tcPr anchor=\"ctr\"><a:marL"), "tcPr still contains child margins")
      let regex = try NSRegularExpression(pattern: "cNvPr id=\"([0-9]+)\"")
      let ns = body as NSString
      let ids = regex.matches(in: body, range: NSRange(location: 0, length: ns.length)).compactMap {
        Int(ns.substring(with: $0.range(at: 1)))
      }
      precondition(!ids.isEmpty && Set(ids).count == ids.count, "Duplicate shape/table ids for \(layout.rawValue): \(ids)")
    }
    let narrow = PresentationElement(id: 0, kind: .text, x: 0, y: 0, width: 1, height: 100, text: "👩🏽‍💻", fontSize: 30)
    precondition(PresentationText.widestLine(narrow) > narrow.width)
    var politeSlides = (0..<4).map { _ in PresentationExample.slide(.m03) }
    for index in politeSlides.indices {
      politeSlides[index].id = UUID()
      politeSlides[index].title = "売上が伸びています"
    }
    let polite = MemoraDocument(title: "文体", kind: .slides, slides: politeSlides)
    precondition(PresentationValidator.issues(for: polite).contains { $0.code == "titleStyle" })
    var vagueTable = PresentationExample.slide(.b09)
    vagueTable.composition?.table?.columns[0] = "観点"
    precondition(PresentationValidator.issues(for: MemoraDocument(title: "表", kind: .slides, slides: [vagueTable])).contains { $0.code == "tableHeader" })
    var punctuation = PresentationExample.slide(.m21)
    punctuation.composition?.items?[0].body = "A — B"
    precondition(PresentationValidator.issues(for: MemoraDocument(title: "文体", kind: .slides, slides: [punctuation])).contains { $0.code == "aiSmell" })
    print("Distinct geometry signatures: \(signatures.count)/65; failures: \(failures)")
    if failures > 0 { exit(1) }
    let catalog = MemoraDocument(title: "65型・架空データ検証", kind: .slides,
      slides: SlideArchetype.allCases.map { layout in
        var slide = PresentationExample.slide(layout)
        slide.title = "\(layout.rawValue) \(layout.title)"
        return slide
      })
    let start = ContinuousClock.now
    let catalogData = PPTXWriter.data(for: catalog)
    let elapsed = start.duration(to: .now)
    try catalogData.write(to: output.appendingPathComponent("catalog-65.pptx"))
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(catalog).write(to: output.appendingPathComponent("catalog-65.json"))
    var mediaBox = CGRect(x: 0, y: 0, width: 960, height: 540)
    let catalogPDF = CGContext(output.appendingPathComponent("catalog-65.pdf") as CFURL, mediaBox: &mediaBox, nil)!
    for slide in catalog.slides {
      catalogPDF.beginPDFPage(nil); catalogPDF.saveGState()
      catalogPDF.setFillColor(PresentationDrawing.color("FFFFFF")); catalogPDF.fill(mediaBox)
      catalogPDF.translateBy(x: 0, y: 540); catalogPDF.scaleBy(x: 1, y: -1)
      PresentationDrawing.draw(PresentationLayoutEngine.elements(for: slide), in: catalogPDF)
      catalogPDF.restoreGState(); catalogPDF.endPDFPage()
    }
    catalogPDF.closePDF()
    print("65-page editable catalog: \(catalogData.count) bytes, PPTX generation \(elapsed) (host Debug; not device latency)")
  }
}
