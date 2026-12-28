import Foundation

/// The kinds of file Memora draws a coloured icon for. The kind comes from the
/// file's own extension, so it never depends on the file being on this iPhone.
enum MemoraFileKind: String, CaseIterable, Sendable {
  case slides, sheet, doc, pdf, image, audio, video, text

  var assetName: String { "file.\(rawValue)" }

  init?(fileExtension: String?) {
    switch fileExtension?.lowercased() {
    case "pptx", "ppt", "potx", "key": self = .slides
    case "xlsx", "xls", "csv", "tsv", "numbers": self = .sheet
    case "docx", "doc", "dotx", "rtf", "pages": self = .doc
    case "pdf": self = .pdf
    case "jpg", "jpeg", "png", "heic", "heif", "gif", "webp", "tif", "tiff": self = .image
    case "m4a", "mp3", "wav", "aac", "caf", "aif", "aiff", "flac": self = .audio
    case "mp4", "mov", "m4v": self = .video
    case "txt", "text", "md", "markdown", "json", "log", "srt", "vtt", "html": self = .text
    default: return nil
    }
  }

  init?(fileName: String?) {
    guard let fileName else { return nil }
    self.init(fileExtension: (fileName as NSString).pathExtension)
  }
}

extension ProjectSource {
  /// Links and notes are not files, so they keep their line icon.
  var fileKind: MemoraFileKind? {
    switch kind {
    case .youtube, .web, .note: nil
    case .pdf: .pdf
    case .image: .image
    case .audio: .audio
    case .video: .video
    case .document:
      MemoraFileKind(fileName: localFileReference) ?? MemoraFileKind(fileName: title) ?? .text
    }
  }
}

extension MemoraDocument {
  /// A generated file shows its own type and a deck shows slides. A page
  /// written inside Memora is not a Word file, so it keeps its line icon.
  var fileKind: MemoraFileKind? {
    if artifactFileReference != nil, let made = MemoraFileKind(fileExtension: artifactFormat) { return made }
    return kind == .slides ? .slides : nil
  }
}
