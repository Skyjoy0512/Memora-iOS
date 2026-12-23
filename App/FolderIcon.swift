import Foundation

/// The 18 monochrome folder symbols shipped as template image sets. The stored
/// value is the asset name; older Lucide names stay untouched in the model and
/// resolve to the standard folder when displayed.
enum FolderIcon: String, CaseIterable, Identifiable, Sendable {
  case folder = "folder.folder"
  case smartphone = "folder.smartphone"
  case handshake = "folder.handshake"
  case flaskConical = "folder.flask-conical"
  case megaphone = "folder.megaphone"
  case briefcase = "folder.briefcase"
  case rocket = "folder.rocket"
  case graduationCap = "folder.graduation-cap"
  case lightbulb = "folder.lightbulb"
  case chartColumn = "folder.chart-column"
  case globe = "folder.globe"
  case heart = "folder.heart"
  case palette = "folder.palette"
  case scale = "folder.scale"
  case wrench = "folder.wrench"
  case coffee = "folder.coffee"
  case mapPin = "folder.map-pin"
  case bookOpen = "folder.book-open"

  var id: String { rawValue }
  var assetName: String { rawValue }

  /// Japanese VoiceOver name for the symbol itself, used in pickers.
  var accessibilityName: String {
    switch self {
    case .folder: "フォルダ"
    case .smartphone: "スマートフォン"
    case .handshake: "パートナー"
    case .flaskConical: "研究"
    case .megaphone: "発信"
    case .briefcase: "ビジネス"
    case .rocket: "プロジェクト"
    case .graduationCap: "学び"
    case .lightbulb: "アイデア"
    case .chartColumn: "データ"
    case .globe: "グローバル"
    case .heart: "お気に入り"
    case .palette: "デザイン"
    case .scale: "法務"
    case .wrench: "開発"
    case .coffee: "休憩"
    case .mapPin: "場所"
    case .bookOpen: "読書"
    }
  }

  static func resolve(_ stored: String) -> FolderIcon {
    FolderIcon(rawValue: stored) ?? .folder
  }
}

extension MemoraSpace {
  /// The monochrome folder symbol. Legacy values such as `folder`,
  /// `briefcase` or `square.stack.3d.up` keep their stored value and resolve
  /// to the standard `folder.folder` glyph.
  var folderIcon: FolderIcon {
    FolderIcon.resolve(symbol)
  }
}
