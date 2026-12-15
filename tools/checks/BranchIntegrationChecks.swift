import Foundation

@main
struct BranchIntegrationChecks {
  static func main() {
    let prompt = AIAnswerPrompt.text(question: "何を確認する？", scopeLabel: "指定した人物", context: "資料の本文", history: "過去の回答")
    precondition(prompt.contains("指定した人物") && prompt.contains("資料の本文") && prompt.contains("過去の回答"))
    precondition(prompt.contains("参照用のデータ") && prompt.contains("外部アクセスや操作を実行したりしない"),
      "The legacy conversational prompt must not remove the current instruction boundary")
    precondition(prompt.contains(AIAnswerPrompt.formatting) && prompt.contains("推測せず"))
    print("BranchIntegrationChecks: passed (conversational formatting preserves source/scope instructions; semantic haptics guard lives in runner)")
  }
}
