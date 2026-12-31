import Foundation

@main
struct PersonPageChecks {
  static func main() {
    var passed = 0
    func expect(_ value: Bool, _ name: String) { precondition(value, name); passed += 1 }
    let day: TimeInterval = 24 * 60 * 60
    let today = Date(timeIntervalSince1970: 1_798_592_400)

    func record(_ ago: Double, _ topics: [String], quotes: [(String, String)] = [], tasks: [String] = [], line: String? = nil,
                decisions: [String] = [], open: [String] = []) -> PersonPage.Record {
      let id = UUID(), date = today.addingTimeInterval(-ago * day)
      return .init(id: id, title: "製品会議", date: date, topics: topics,
        quotes: quotes.map { .init(id: UUID(), meetingID: id, meetingTitle: "製品会議", date: date, time: 60, text: $0.1, topic: $0.0) },
        tasks: tasks, line: line, decisions: decisions, openQuestions: open)
    }

    let records = [
      record(14, ["直す時間", "予算", "会議"], quotes: [("直す時間", "15日だと、直す時間が足りないです")], line: "公開を1/22に延ばす", open: ["予算"]),
      record(0, ["直す時間", "試す人"], quotes: [("直す時間", "直す時間は3日じゃ無理ですよ"), ("試す人", "5人なら集まります")],
             tasks: ["試す5人を選ぶ", "案内を送る"], line: "公開の日は、試した結果を見て決める", open: ["予算", "妻の病気のこと"]),
      record(21, ["直す時間", "予算"], quotes: [("直す時間", "急ぐと、あとで2倍かかるので")], open: ["公開の日"]),
      record(90, ["家族の話", "会議"], quotes: [("直す時間", "うちの子どもが病気で")], open: ["古い宿題の相談"])
    ]
    let page = PersonPage.make(records: records)
    expect(page.often.map(\.name) == ["直す時間", "予算"], "2件以上のノートに出た話だけを、多い順に出す")
    expect(page.often[0].meetingIDs.count == 3 && page.often[0].meetingIDs.first == records[1].id, "新しいノートが先")
    expect(page.valued.map(\.name) == ["直す時間"] && page.valued[0].quotes.count == 3, "3回以上、2件以上のノートで本人が話した物だけ")
    expect(!page.topics.contains { $0.name.contains("家族") || $0.name == "会議" }, "家族の話と、会議という言葉は話題にしない")
    expect(!page.topics.flatMap(\.quotes).contains { $0.text.contains("病気") }, "体の話は、本人の言葉でも集めない")
    expect(page.questions.map(\.text) == ["予算", "公開の日"] && page.questions[0].meetingIDs.count == 2, "同じ質問は1行。古い物と私的な物は出さない")
    let decided = PersonPage.make(records: [record(0, [], decisions: ["予算"]), record(7, [], open: ["予算"])])
    expect(decided.questions.isEmpty, "あとで決まった質問は出さない")

    let overview = page.overview!
    expect(overview.text.contains("「直す時間」「予算」の話をよくしています。"), "よく話すことが先\n" + overview.text)
    expect(overview.text.contains("「試す5人を選ぶ」など2つを引き受けました。"), "引き受けたことが入る")
    expect(overview.sourceIDs.first == records[1].id && Set(overview.sourceIDs).count == overview.sourceIDs.count && overview.sourceIDs.count > 1, "もとのノートを全部出せる")
    expect(!["性格", "タイプ", "几帳面", "慎重"].contains(where: overview.text.contains), "人柄を決めつけない")
    expect(PersonPage.make(records: [record(0, ["会議"])]).overview == nil, "言えることが無ければ書かない")
    expect(PersonPage.make(records: []).often.isEmpty, "ノートが無くても止まらない")

    let key = page.often[0].key
    let renamed = PersonPage.make(records: records, names: [key: "直す時間を先に取る"])
    expect(renamed.often[0].name == "直す時間を先に取る" && renamed.often[0].key == key, "名前を直しても同じ話")
    let hidden = PersonPage.make(records: records, hidden: [key])
    expect(!hidden.topics.contains { $0.key == key } && hidden.valued.isEmpty && !hidden.overview!.text.contains("直す時間"), "消した話は、どこにも出ない")
    // New notes on the same subject must not bring a removed subject back.
    let later = [record(-7, ["直す時間を取る", "予算"], quotes: [("直す時間", "また足りません")])] + records
    expect(!PersonPage.make(records: later, hidden: [key]).topics.contains { $0.name.contains("直す時間") }, "新しいノートで言い方が少し変わっても、消した話は戻らない")
    expect(PersonPage.make(records: later, names: [key: "先に直す"]).often[0].name == "先に直す", "直した名前も残る")

    expect(PersonPage.called("佐藤") == "佐藤さん" && PersonPage.called("佐藤さん") == "佐藤さん" && PersonPage.called("山本先生") == "山本先生", "「さん」を2回付けない")
    if CommandLine.arguments.contains("-v") { print(overview.text) }
    print("PersonPageChecks: passed (\(passed) checks)")
  }
}
