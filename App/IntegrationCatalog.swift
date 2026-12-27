import Foundation

struct IntegrationCatalog: Identifiable {
  var id: String
  var name: String
  var summary: String
  var permissions: String
  var isImplemented: Bool

  func connectionLabel(isConnected: Bool) -> String {
    guard isImplemented else { return "準備中" }
    return isConnected ? "接続済み" : "未接続"
  }

  var capabilities: [String] {
    switch id {
    case "gmail": ["必要なメールを探す", "本文を読んで、回答に使う"]
    case "calendar": ["予定を確認する", "内容を確認して予定を追加する"]
    case "notion": ["指定したページに文書を作成する"]
    case "mcp": ["接続したサービスのツールをAsk AIで使う"]
    case "github": ["Issueを検索・閲覧する", "Pull Requestの内容を確認する"]
    case "linear": ["Issueを検索・閲覧する", "進行中の項目を確認する"]
    default: []
    }
  }

  var aliases: [String] {
    switch id {
    case "gmail": ["Google Mail", "メール", "ジーメール"]
    case "calendar": ["Calendar", "予定", "カレンダー"]
    case "notion": ["ノーション", "ページ"]
    case "mcp": ["プラグイン", "連携", "server"]
    case "drive": ["ドライブ", "Google Drive"]
    case "github": ["ギットハブ", "Issue", "Pull Request"]
    case "linear": ["リニア", "Issue", "プロジェクト", "課題"]
    default: []
    }
  }
  var toolNames: [String] {
    switch id {
    case "gmail": ["search_email", "read_email"]
    case "calendar": ["read_calendar", "create_calendar_event"]
    case "notion": ["save_to_notion"]
    default: []
    }
  }

  static var services: [IntegrationCatalog] {
    [
      .init(id: "gmail", name: "Gmail", summary: "メールを検索・閲覧します。送信はしません。", permissions: "読み取り専用。取得した内容は選択中のAIに渡されます。", isImplemented: true),
      .init(id: "calendar", name: "この端末のカレンダー", summary: "予定を確認し、承認した予定を登録します。", permissions: "登録前に内容を確認します。Google Calendarへの直接接続ではありません。", isImplemented: true),
      .init(id: "notion", name: "Notion", summary: "指定した親ページにページを作成します。", permissions: "作成前に内容を確認します。ページの検索・閲覧には未対応です。", isImplemented: true),
      .init(id: "mcp", name: "外部ツール", summary: "指定した接続先の道具をAsk AIで使います。", permissions: "接続先・ツール・料金を確認してください。自動実行は確認済みの無料の読み取りのみです。", isImplemented: true),
      .init(id: "drive", name: "Google Drive", summary: "このサービスとの連携は準備中です。", permissions: "接続・ファイル取得は未実装です。", isImplemented: false),
      .init(id: "github", name: "GitHub", summary: "Issue・Pull Requestを検索・閲覧します。", permissions: "GitHubの公式な読み取り専用接続です。読み取り用のトークンが必要です。取得した内容は選択中のクラウドAIに渡されます。", isImplemented: true),
      .init(id: "linear", name: "Linear", summary: "Issueや進行中の項目を検索・閲覧します。", permissions: "Linearの公式な読み取り専用接続です。Read権限のAPIキーが必要です。取得した内容は選択中のクラウドAIに渡されます。", isImplemented: true)
    ]
  }
}
