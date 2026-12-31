import Foundation

/// Charts are editable vector shapes, avoiding Quick Look's missing native-chart path.
/// Office's chart-data editor is not available for these shapes; data is edited in Memora.
enum PresentationOOXML {
  /// Simple unmerged data tables supported by the layout engine. Visual tables
  /// (heat maps, bubble/harvey encodings, nested groups, highlighted columns)
  /// stay as editable shapes because PowerPoint tables have no equivalent.
  private static func tableFrame(for slide: DocumentSlide) -> (x: Double, y: Double, width: Double, height: Double)? {
    guard let content = slide.composition, let table = content.table,
          table.columns.count >= 2, table.columns.count <= 6,
          table.rows.count >= 1, table.rows.count <= 6,
          table.rows.allSatisfy({ $0.count == table.columns.count }) else { return nil }
    switch content.layout {
    case .b07: return (54, 154, 580, 294)
    case .b09: return (54, 156, 852, 304)
    case .m11: return (54, 178, 852, 282)
    case .m18: return (54, 166, 852, 294)
    default: return nil
    }
  }

  private static func tableXML(for slide: DocumentSlide, frame: (x: Double, y: Double, width: Double, height: Double), shapeID: Int) -> String? {
    guard let table = slide.composition?.table else { return nil }
    let columns = table.columns.count
    let rows = table.rows.count + 1
    let columnWidth = max(1, Int((Double(emu(frame.width)) / Double(columns)).rounded()))
    let rowHeight = max(1, Int((Double(emu(frame.height)) / Double(rows)).rounded()))
    let grid = (0..<columns).map { _ in "<a:gridCol w=\"\(columnWidth)\"/>" }.joined()
    func cell(_ text: String, header: Bool) -> String {
      let border = header ? "<a:lnB w=\"19050\"><a:solidFill><a:srgbClr val=\"0D0D0D\"/></a:solidFill></a:lnB>" : ""
      return "<a:tc><a:txBody><a:bodyPr/><a:lstStyle/><a:p><a:r><a:rPr lang=\"ja-JP\" sz=\"\(header ? 1500 : 1300)\" b=\"\(header ? 1 : 0)\"><a:solidFill><a:srgbClr val=\"0D0D0D\"/></a:solidFill><a:latin typeface=\"Helvetica Neue\"/><a:ea typeface=\"Hiragino Sans\"/></a:rPr><a:t>\(escape(text))</a:t></a:r></a:p></a:txBody><a:tcPr marL=\"91440\" marR=\"91440\" marT=\"45720\" marB=\"45720\" anchor=\"ctr\">\(border)</a:tcPr></a:tc>"
    }
    var rowXML = "<a:tr h=\"\(rowHeight)\">" + table.columns.map { cell($0, header: true) }.joined() + "</a:tr>"
    for row in table.rows {
      rowXML += "<a:tr h=\"\(rowHeight)\">" + row.map { cell($0, header: false) }.joined() + "</a:tr>"
    }
    // p:xfrm is the presentationml wrapper; its a:off/a:ext children stay DrawingML.
    let transform = "<p:xfrm><a:off x=\"\(emu(frame.x))\" y=\"\(emu(frame.y))\"/><a:ext cx=\"\(emu(frame.width))\" cy=\"\(emu(frame.height))\"/></p:xfrm>"
    return "<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id=\"\(shapeID)\" name=\"Memora Table\"/><p:cNvGraphicFramePr><a:graphicFrameLocks noGrp=\"1\"/></p:cNvGraphicFramePr><p:nvPr/></p:nvGraphicFramePr>\(transform)<a:graphic><a:graphicData uri=\"http://schemas.openxmlformats.org/drawingml/2006/table\"><a:tbl><a:tblPr firstRow=\"1\" bandRow=\"0\"/><a:tblGrid>\(grid)</a:tblGrid>\(rowXML)</a:tbl></a:graphicData></a:graphic></p:graphicFrame>"
  }

  /// Shapes for one page, replacing a supported simple table's shape fallback
  /// with a native DrawingML table while keeping every other element intact.
  static func pageBody(for page: SlidePage) -> String {
    let elements = page.elements ?? []
    guard let slide = page.sourceSlide, let frame = tableFrame(for: slide) else {
      return shapes(elements)
    }
    // Shape ids use e.id + 2; keep the table id above every shape on the page.
    let shapeID = (elements.map(\.id).max() ?? 0) + 3
    guard let table = tableXML(for: slide, frame: frame, shapeID: shapeID) else {
      return shapes(elements)
    }
    return shapes(elements.filter { !$0.inTable }) + table
  }

  static func shapes(_ elements: [PresentationElement], schemeColors: [String: String] = [:], lightenedColors: Set<String> = []) -> String {
    func color(_ hex: String) -> String {
      if let role = schemeColors[hex], ["bg1", "bg2", "tx1", "tx2", "accent1", "accent2", "accent3", "accent4", "accent5", "accent6"].contains(role) {
        let tint = lightenedColors.contains(hex) ? "<a:lumMod val=\"20000\"/><a:lumOff val=\"80000\"/>" : ""
        return "<a:schemeClr val=\"\(role)\">\(tint)</a:schemeClr>"
      }
      return "<a:srgbClr val=\"\(hex)\"/>"
    }
    return elements.map { e in
      if e.kind == .line, let first = e.points.first, let last = e.points.last {
        let flip = (first.x > last.x ? " flipH=\"1\"" : "") + (first.y > last.y ? " flipV=\"1\"" : "")
        let frame = "<a:xfrm\(flip)><a:off x=\"\(emu(e.x))\" y=\"\(emu(e.y))\"/><a:ext cx=\"\(max(1, emu(e.width)))\" cy=\"\(max(1, emu(e.height)))\"/></a:xfrm>"
        return "<p:cxnSp><p:nvCxnSpPr><p:cNvPr id=\"\(e.id + 2)\" name=\"Memora connector \(e.id)\"/><p:cNvCxnSpPr/><p:nvPr/></p:nvCxnSpPr><p:spPr>\(frame)<a:prstGeom prst=\"line\"><a:avLst/></a:prstGeom><a:ln w=\"12700\"><a:solidFill>\(color(e.color))</a:solidFill></a:ln></p:spPr><p:style><a:lnRef idx=\"0\"><a:schemeClr val=\"accent1\"/></a:lnRef><a:fillRef idx=\"0\"><a:schemeClr val=\"accent1\"/></a:fillRef><a:effectRef idx=\"0\"><a:schemeClr val=\"accent1\"/></a:effectRef><a:fontRef idx=\"minor\"><a:schemeClr val=\"tx1\"/></a:fontRef></p:style></p:cxnSp>"
      }
      let frame = transform(x: e.x, y: e.y, width: e.width, height: e.height)
      let fill = e.fill.map { "<a:solidFill>\(color($0))</a:solidFill>" } ?? "<a:noFill/>"
      var geometry: String
      switch e.kind {
      case .line, .polygon:
        let w = max(1, emu(e.width)), h = max(1, emu(e.height))
        let points = e.points.enumerated().map { i, p in
          "<a:\(i == 0 ? "moveTo" : "lnTo")><a:pt x=\"\(emu(p.x - e.x))\" y=\"\(emu(p.y - e.y))\"/></a:\(i == 0 ? "moveTo" : "lnTo")>"
        }.joined()
        geometry = "<a:custGeom><a:avLst/><a:gdLst/><a:ahLst/><a:cxnLst/><a:rect l=\"0\" t=\"0\" r=\"r\" b=\"b\"/><a:pathLst><a:path w=\"\(w)\" h=\"\(h)\" fill=\"\(e.kind == .line ? "none" : "norm")\">\(points)\(e.kind == .polygon ? "<a:close/>" : "")</a:path></a:pathLst></a:custGeom>"
      default:
        if e.kind == .rectangle, e.cornerRadius > 0 {
          // PowerPoint stores the radius as a share of the shorter side.
          let share = Int((min(0.5, e.cornerRadius / max(1, min(e.width, e.height))) * 100_000).rounded())
          geometry = "<a:prstGeom prst=\"roundRect\"><a:avLst><a:gd name=\"adj\" fmla=\"val \(share)\"/></a:avLst></a:prstGeom>"
          break
        }
        geometry = "<a:prstGeom prst=\"\(e.kind == .ellipse ? "ellipse" : "rect")\"><a:avLst/></a:prstGeom>"
      }
      let stroke = e.kind == .line ? "<a:ln w=\"12700\"><a:solidFill>\(color(e.color))</a:solidFill></a:ln>" : "<a:ln><a:noFill/></a:ln>"
      var body = ""
      if e.kind == .text {
        let sz = Int(e.fontSize * 100), lineHeight = Int(e.fontSize * 130)
        let paragraphs = PresentationText.lines(e).map { line in
          "<a:p><a:pPr><a:lnSpc><a:spcPts val=\"\(lineHeight)\"/></a:lnSpc><a:buNone/></a:pPr><a:r><a:rPr lang=\"ja-JP\" sz=\"\(sz)\" b=\"\(e.bold ? 1 : 0)\"><a:solidFill>\(color(e.color))</a:solidFill><a:latin typeface=\"\(escape(e.latinFontName ?? e.fontName))\"/><a:ea typeface=\"\(escape(e.fontName))\"/></a:rPr><a:t xml:space=\"preserve\">\(escape(line))</a:t></a:r><a:endParaRPr lang=\"ja-JP\" sz=\"\(sz)\"/></a:p>"
        }.joined()
        body = "<p:txBody><a:bodyPr wrap=\"none\" lIns=\"0\" tIns=\"0\" rIns=\"0\" bIns=\"0\"><a:noAutofit/></a:bodyPr><a:lstStyle/>\(paragraphs)</p:txBody>"
      }
      return "<p:sp><p:nvSpPr><p:cNvPr id=\"\(e.id + 2)\" name=\"Memora \(e.kind.rawValue) \(e.id)\"/><p:cNvSpPr\(e.kind == .text ? " txBox=\"1\"" : "")/><p:nvPr/></p:nvSpPr><p:spPr>\(frame)\(geometry)\(fill)\(stroke)</p:spPr>\(body)</p:sp>"
    }.joined()
  }

  private static func emu(_ value: Double) -> Int { Int((value * 12_700).rounded()) }
  private static func transform(x: Double, y: Double, width: Double, height: Double) -> String {
    "<a:xfrm><a:off x=\"\(emu(x))\" y=\"\(emu(y))\"/><a:ext cx=\"\(max(1, emu(width)))\" cy=\"\(max(1, emu(height)))\"/></a:xfrm>"
  }
  private static func escape(_ value: String) -> String {
    String(value.unicodeScalars.filter { $0 == "\t" || $0 == "\n" || $0 == "\r" || $0.value >= 0x20 && $0.value != 0xFFFE && $0.value != 0xFFFF })
      .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }
}
