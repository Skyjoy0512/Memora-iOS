import Foundation

struct ArtifactSourceRow: Identifiable {
  var target: ArtifactSourceTarget
  var title: String
  var hasChanged: Bool?
  var allowsCloudAI: Bool
  var canOpen: Bool
  var id: ArtifactSourceTarget { target }

  var status: String {
    guard canOpen else { return "元の情報が見つかりません" }
    let change = hasChanged.map { $0 ? "作ったあとに変わりました" : "作った時のまま" } ?? "作った時の内容は残っていません"
    return allowsCloudAI ? change : change + "・外部AIへの送信不可"
  }
}
