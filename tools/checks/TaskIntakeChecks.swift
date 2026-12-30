import Foundation

@main
struct TaskIntakeChecks {
  static func main() {
    typealias T = TaskIntake
    var passed = 0
    func turns(_ rows: [(String?, String)]) -> [T.Turn] { rows.enumerated().map { .init(id: "s\($0.offset)", speakerID: $0.element.0, text: $0.element.1) } }
    func expect(_ rows: [(String?, String)], _ owner: String?, _ evidence: [Int], voice: String? = "A", others: [String] = ["田中一郎", "佐藤花子"], _ want: T.Place, _ name: String) {
      let got = T.place(.init(title: "仕事", owner: owner, evidence: evidence.map { "s\($0)" }),
        me: .init(names: ["鈴木太郎"], speakerID: voice, otherNames: others), turns: turns(rows))
      precondition(got == want, "\(name): \(got)"); passed += 1
    }
    // 一覧に入る
    expect([("A", "予算は、私のほうで2案作ります")], "私", [0], .mine(.tookItOn), "自分の声で引き受けた")
    expect([("B", "案内は鈴木さん、お願いします"), ("A", "はい")], "鈴木さん", [0], .mine(.acceptedRequest), "名前で頼まれて受けた")
    expect([("B", "案内は鈴木さん、お願いします"), ("C", "助かります"), ("A", "わかりました")], "鈴木", [0], .mine(.acceptedRequest), "間に別の人がはさまった")
    expect([("A", "じゃあそれは僕がやっておきます")], nil, [0], .mine(.tookItOn), "担当の記載がなくても声で分かる")
    // 確かめる
    expect([("B", "予算は、私のほうで2案作ります")], "私", [0], voice: nil, .ask(.voiceUnknown), "声の登録がない時の「私」")
    expect([("B", "案内は鈴木さん、お願いします"), ("A", "はい")], "鈴木さん", [0], voice: nil, .ask(.voiceUnknown), "声の登録がない時の名前")
    expect([("B", "案内は鈴木さん、お願いします"), ("C", "では次の話です"), ("B", "はい"), ("C", "予算ですが")], "鈴木さん", [0], .ask(.noAnswer), "返事がない")
    expect([("B", "案内は鈴木さん、お願いします"), ("A", "はい")], "鈴木さん", [0], others: ["鈴木花子"], .ask(.sameName), "同じ名字の人がいる")
    expect([("A", "鈴木が担当と聞いています")], "鈴木太郎", [0], .ask(.notAPromise), "約束の言葉ではない")
    expect([("B", "案内は鈴木さん、お願いします"), ("A", "それは金曜でしたっけ")], "鈴木さん", [0], .ask(.noAnswer), "聞き返しただけ")
    // 議事録だけ
    expect([("B", "予算は、私のほうで2案作ります")], "私", [0], .recordOnly(.someoneElse), "ほかの人が言った「私」")
    expect([("B", "試す人は私が選びます")], "佐藤", [0], .recordOnly(.someoneElse), "ほかの人の担当")
    expect([("B", "だれかがアンケートを作らないと")], nil, [0], .recordOnly(.nobodyNamed), "担当が出ていない")
    expect([("A", "アンケートも作りたいですね")], nil, [0], .recordOnly(.nobodyNamed), "自分の思いつき")
    expect([("A", "来週までに作りましょうか")], nil, [0], .recordOnly(.nobodyNamed), "自分の問いかけ")
    expect([("A", "資料はもう送っています")], nil, [0], .recordOnly(.nobodyNamed), "もうした事")
    expect([("B", "鈴木さん、お願いできますか"), ("A", "すみませんが今週はむずかしいです")], "鈴木さん", [0], .recordOnly(.someoneElse), "ことわった")
    expect([("A", "予算は私が作ります")], "私", [], .recordOnly(.noEvidence), "根拠がない")
    // 名前
    for name in ["鈴木", "鈴木さん", "鈴木 太郎", "鈴木太郎さん", "鈴木部長", "太郎くん"] { precondition(T.match(name, me: .init(names: ["鈴木太郎"])) == .me, name); passed += 1 }
    for name in ["田中さん", "鈴", "木村さん"] { precondition(T.match(name, me: .init(names: ["鈴木太郎"])) != .me, name); passed += 1 }
    // 重なり
    let old = T.Open(id: UUID(), title: "予算の案を2つ用意する", seriesID: "product")
    func same(_ title: String, _ series: String?) -> Bool { T.existing(for: .init(title: title, evidence: []), seriesID: series, open: [old]) != nil }
    precondition(same("予算の案を2つ用意", "product") && same("予算の案を2つ用意すること", "product")); passed += 1
    precondition(!same("案内の文を書く", "product") && !same("予算の案を2つ用意する", "other") && !same("予算の案を2つ用意する", nil)); passed += 1
    expect([("A", "予算は私が作ります")], "鈴木", [], .ask(.noEvidence), "自分の名前なのに発言が見つからない")
    expect([("B", "看板の会社に電話しないと"), ("B", "鈴木さん、お願いします"), ("A", "はい")], "鈴木さん", [0], .mine(.acceptedRequest), "名前が次の発言に出る")
    expect([(nil, "鈴木さん、看板お願いします"), (nil, "はい")], "鈴木さん", [0], voice: nil, .ask(.voiceUnknown), "声を分けていない録音")
    planChecks(&passed)
    print("TaskIntakeChecks: passed (\(passed) checks)")
  }

  static func planChecks(_ passed: inout Int) {
    typealias P = TaskIntakePlan
    let day = { (d: Int) in Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 10))! }
    func line(_ speaker: String, _ text: String, certain: Bool = false, id: String? = nil) -> TranscriptSegment {
      TranscriptSegment(id: UUID(), speaker: speaker, speakerIsCertain: certain, timestamp: 0, text: text,
        speakerID: id, identificationStatus: certain ? .manual : id == nil ? .unassigned : .anonymous)
    }
    func check(_ ok: Bool, _ name: String) { precondition(ok, name); passed += 1 }
    let names = ["鈴木太郎"]
    // 声を分ける前は、全部「確かめる」。名前を付けると、決まる。
    let mine = line("話者1", "予算の案は、私のほうで2つ作ります", id: "S1")
    let hers = line("話者2", "試す人は、私が選んでおきます", id: "S2")
    var record = P.Record(id: UUID(), date: day(17), transcript: [mine, hers])
    let actions = [SummaryActionItem(title: "予算の案を2つ作る", owner: "私", due: "12/24", sourceSegmentIDs: [mine.id.uuidString]),
                   SummaryActionItem(title: "試す人を選ぶ", owner: "私", sourceSegmentIDs: [hers.id.uuidString.lowercased()]),
                   SummaryActionItem(title: "会場をおさえる", owner: "佐藤さん")]
    let first = P.make(actions, record: record, names: names, tasks: [], now: day(17))
    check(first.mineCount == 0 && first.askCount == 2 && first.added.count == 3, "声が分からない時は聞く")
    check(first.added[2].ownedByMe == false && first.added[2].assignee == "佐藤さん", "ほかの人の名前は残す")
    record.transcript[0].speaker = "自分"; record.transcript[0].speakerIsCertain = true
    record.transcript[1].speaker = "佐藤"; record.transcript[1].speakerIsCertain = true
    let named = P.reconsidered(record: record, names: names, tasks: first.tasks)
    check(named[0].ownedByMe == true && named[0].ownerNeedsConfirmation == nil, "名前を付けると自分の一覧へ")
    check(named[1].ownedByMe == false && named[1].assignee == "佐藤", "「私」が佐藤さんだと分かる")
    check(!TaskOwnership.isMine(named[1], names: names) && TaskOwnership.isMine(named[0], names: names), "持ち主の決まりと合う")
    // 登録した声でも同じ
    var byVoice = P.Record(id: record.id, date: day(17), transcript: [mine, hers]); byVoice.ownVoiceID = "S1"
    let heard = P.make(actions, record: byVoice, names: names, tasks: [], now: day(17))
    check(heard.mineCount == 1 && heard.askCount == 0, "登録した声で決まる")
    // 自分で決めたものは動かさない
    var settled = first.tasks
    settled[0].ownedByMe = false; settled[0].ownerNeedsConfirmation = nil; settled[0].trail?.ownerSetByHand = true
    check(P.reconsidered(record: record, names: names, tasks: settled)[0].ownedByMe == false, "手で決めたら動かない")
    // 次の週
    var next = P.Record(id: UUID(), date: day(24), transcript: [line("自分", "予算の案は、来週までに2つ作ります", certain: true)])
    next.earlierIDs = [record.id]
    let again = [SummaryActionItem(title: "予算の案を2つ作る", owner: "私", due: "1/15")]
    let second = P.make(again, record: next, names: names, tasks: named, now: day(24))
    check(second.added.isEmpty && second.tasks.count == 3 && second.changedIDs == [named[0].id], "同じ宿題は1つのまま")
    check(Calendar.current.dateComponents([.year, .month, .day], from: second.tasks[0].dueDate!) == DateComponents(year: 2027, month: 1, day: 15)
      && second.tasks[0].trail?.earlierDueDate != nil && second.tasks[0].trail?.laterMeetingIDs == [next.id], "日だけ変わる")
    check(P.make(again, record: next, names: names, tasks: second.tasks, now: day(24)).added.isEmpty, "要約し直しても増えない")
    var held = named; held[0].trail?.dueSetByHand = true
    check(P.make(again, record: next, names: names, tasks: held).tasks[0].dueDate == named[0].dueDate, "自分で決めた日は変えない")
    next.earlierIDs = []
    check(P.make(again, record: next, names: names, tasks: named).added.count == 1, "別の会議なら別の宿題")
    next.earlierIDs = [record.id]
    let refused = P.make(again, record: next, names: names, tasks: settled)
    check(refused.added.count == 1 && refused.askCount == 0 && refused.added[0].ownedByMe == false, "ちがうと答えた宿題は、また聞かない")
    var done = named; done[0].isCompleted = true
    check(P.make(again, record: next, names: names, tasks: done).added.count == 1, "終えた宿題がまた出たら新しく足す")
    // 前の版で作ったタスク
    let old = MemoraTask(id: UUID(), title: "予算の案を2つ作る", meetingID: record.id, assignee: "鈴木太郎", isCompleted: false)
    check(P.make(again, record: next, names: names, tasks: [old]).added.isEmpty, "前の版のタスクにも続けられる")
    let data = try! JSONEncoder().encode(second.tasks[0]); check(try! JSONDecoder().decode(MemoraTask.self, from: data) == second.tasks[0], "保存して戻る")
    var json = try! JSONSerialization.jsonObject(with: data) as! [String: Any]; json["trail"] = "こわれた値"
    check((try? JSONDecoder().decode(MemoraTask.self, from: JSONSerialization.data(withJSONObject: json)))?.trail == nil, "印がこわれてもタスクは残る")
    // 一人のメモ
    let memo = P.Record(id: UUID(), date: day(17), transcript: [line("話者1", "帰りに牛乳を買う", id: "S1"), line("話者1", "あと佐藤さんに地図を送ってもらう", id: "S1")])
    let own = P.make([SummaryActionItem(title: "牛乳を買う"), SummaryActionItem(title: "地図を送る", owner: "佐藤さん")], record: memo, names: names, tasks: [])
    check(own.mineCount == 1 && own.added[1].ownedByMe == false, "声が1人だけのメモは自分の宿題")
    var unheard = memo; unheard.transcript[0].speakerID = nil; unheard.transcript[1].speakerID = nil
    check(P.make([SummaryActionItem(title: "牛乳を買う")], record: unheard, names: names, tasks: []).mineCount == 0, "声を分けていない時は決めつけない")
    // しばらく動いていない
    var rest = MemoraTask(id: UUID(), title: "a", isCompleted: false, trail: TaskTrail(createdAt: day(1)))
    check(!rest.isResting(recordedAt: nil, now: day(14)) && rest.isResting(recordedAt: nil, now: day(16)), "2週間")
    rest.dueDate = day(20); check(!rest.isResting(recordedAt: nil, now: day(28)), "期限が近いものは残す")
    rest.markMoved(day(27)); rest.dueDate = nil; check(!rest.isResting(recordedAt: nil, now: day(30)), "さわると戻る")
    check(!MemoraTask(id: UUID(), title: "a", isCompleted: false).isResting(recordedAt: nil, now: day(30)), "いつ作ったか分からないものは動かさない")
    // 発言のIDがない時
    let found = P.lines(for: "予算の案を2つ作る", given: ["まちがい"], in: P.turns(of: byVoice, names: names))
    check(found == [mine.id.uuidString], "言葉の近い発言を探す")
  }
}
