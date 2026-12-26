import CoreGraphics

/// Geometry shared by the minutes and summary screens that the design fixes
/// outside the general four-point rhythm.
enum MinutesLayout {
  static let photoSize: CGFloat = 150
  static let photoRadius: CGFloat = 18
  static let rowHeight: CGFloat = 60
  static let depthIndent: CGFloat = 28
  static let folderTile: CGFloat = 40
  static let folderIcon: CGFloat = 24
  static let cardHorizontalPadding: CGFloat = 16
  static let cardRowMinHeight: CGFloat = 52
  static let cardIcon: CGFloat = 22
  static let checkCircle: CGFloat = 22
  static let checkTouchOverlap: CGFloat = 10
  static let segmentFace: CGFloat = 34
  static let mapFace: CGFloat = 28
  static let talkMapFaceSpacing: CGFloat = 12
  static let quoteCardMinHeight: CGFloat = 71
  static let quoteCardRadius: CGFloat = 20
  static let speakerRowMinHeight: CGFloat = 53
  static let pdfCardWidth: CGFloat = 310
  static let pdfCardRadius: CGFloat = 30
  static let pdfPageStackWidth: CGFloat = 150
  static let pdfPageStackHeight: CGFloat = 113
  static let pdfProgressWidth: CGFloat = 260
  static let selectionCardRadius: CGFloat = 14
  static let sheetRowPadding: CGFloat = 12
  static let talkTagSize = CGSize(width: 56, height: 26)
  static let talkTagRadius: CGFloat = 13
  static let playbackRadius: CGFloat = 18
  static let playbackHeight: CGFloat = 44
  static let playbackRates: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 2]
  static let searchFieldRadius: CGFloat = 22
  static let selectedFaceSize: CGFloat = 56
  static let dropFolderSize: CGFloat = 96
  static let dropFolderIcon: CGFloat = 64
  static let dropPaperSize = CGSize(width: 44, height: 56)
  static let dropPaperRadius: CGFloat = 6
}
