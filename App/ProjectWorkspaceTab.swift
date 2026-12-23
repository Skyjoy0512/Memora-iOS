import SwiftUI

/// Stable stored identifiers; the visible folder keeps one fixed order:
/// Overview, Files, Chat, Artifacts. Legacy cases stay for restored values.
enum ProjectWorkspaceTab: String, CaseIterable, Identifiable {
  case overview
  case files
  case documents
  case sources
  case chat
  case images

  static let visibleOrder: [ProjectWorkspaceTab] = [.overview, .files, .chat, .documents]

  var id: String { rawValue }

  var title: String {
    switch self {
    case .overview: "概要"
    case .files: "ファイル"
    case .documents: "成果物"
    case .sources: "ソース"
    case .chat: "チャット"
    case .images: "画像"
    }
  }

  var emptyTitle: LocalizedStringKey {
    switch self {
    case .overview, .files: "ファイルはまだありません"
    case .documents: "成果物はまだありません"
    case .sources: "ソースはまだありません"
    case .chat: "チャットを始める"
    case .images: "写真はまだありません"
    }
  }

  var emptyDescription: LocalizedStringKey {
    switch self {
    case .overview, .files: "録音や資料をこのフォルダにまとめると、ここから開けます。"
    case .documents: "頼むと、このフォルダの記録から資料やスライドを作れます。"
    case .sources: "リンク・ファイル・メモをまとめられます。"
    case .chat: "このフォルダの記録をAIに聞けます。"
    case .images: "記録のノートに写真を追加すると、ここにまとまります。"
    }
  }

  var emptyIcon: MemoraIcon {
    switch self {
    case .overview, .files: .folder
    case .documents: .docText
    case .sources: .link
    case .chat: .chatBubble
    case .images: .photo
    }
  }

  var emptyActionTitle: LocalizedStringKey {
    switch self {
    case .overview, .files: "録音を追加"
    case .documents: "AIに資料を作ってもらう"
    case .sources: "ソースを追加"
    case .chat: "チャットを始める"
    case .images: "写真を追加"
    }
  }

  var emptyActionIcon: MemoraIcon {
    switch self {
    case .overview, .files: .waveform
    case .documents: .sparkles
    case .sources: .paperclip
    case .chat: .squareAndPencil
    case .images: .camera
    }
  }
}
