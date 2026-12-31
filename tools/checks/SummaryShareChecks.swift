import Foundation

@main
struct SummaryShareChecks {
  typealias Item = SummaryView.Item
  static func main() {
    var passed = 0
    func expect(_ value: Bool, _ name: String) { precondition(value, name); passed += 1 }

    // Every picture has words, and every label, value and unit survives in them.
    for view in samples {
      let text = SummaryViewText.plain(view)
      expect(!SummaryViewText.lines(view).isEmpty, "\(view.kind) に文がある")
      for item in view.items {
        for part in [item.value, item.group, view.kind == .monthDates || view.kind == .dateMoved ? nil : item.label, item.note].compactMap({ $0 }) {
          expect(text.contains(part), "\(view.kind) の「\(part)」が文に残る")
        }
      }
      expect(!SummaryViewText.html(view).contains("style"), "\(view.kind) のHTMLは飾りなし")
      if CommandLine.arguments.contains("-v") { print(text, "\n") }
    }
    expect(Set(samples.map(\.kind)).count == SummaryViewKind.allCases.count, "全部の見せ方")
    expect(SummaryViewText.html(.init(kind: .stopped, title: "A<b>をやめる", items: [Item(label: "A&B", state: .rejected)])).contains("A&lt;b&gt;"), "HTMLの記号")

    let markdown = "# 商談\n## 状況\n- **電話の分**を手で入れ直す\n  - 影響：月に40時間\n| 案 | 値段 | 駅から |\n|---|---|---|\n| A | 9.2万円 | 12分 |\n- [ ] 見積もり\n[資料](https://example.com/a)と[記録](memora://x)"
    let plain = MarkdownPlainText.make(markdown)
    expect(plain == "■ 商談\n■ 状況\n・電話の分を手で入れ直す\n　→ 影響：月に40時間\n・A：値段 9.2万円、駅から 12分\n□ 見積もり\n資料（https://example.com/a）と記録", "Markdownの記号が残らない\n" + plain)

    let sale = SummaryShare(title: "お打ち合わせのまとめ", date: "12/30(水)", place: "48分、田中・鈴木", headline: "決めるのは高橋部長",
      greeting: "お時間をいただき、ありがとうございました。話したことをまとめました。", overview: "予約の受け方について、今のやり方とご希望をうかがいました。",
      views: [], decisions: [.init(text: "1/8(金)までに、見積もりをお送りします", details: ["理由：先に出した会社が有利"]), .init(text: "値引きは10%まで", isInternal: true)],
      askNext: [.init(text: "使う人の数"), .init(text: "始めたい日"), .init(text: "ほかに見ている会社", isInternal: true)],
      internalNotes: [.init(text: "年60万円くらいまでなら出せそう", isInternal: true)])
    let every = Set(SummaryShare.Part.allCases)
    for form in SummaryShare.Form.allCases {
      let outside = sale.text(for: .outside, form: form, parts: every)
      expect(!["60万円", "高橋部長", "ほかに見ている会社", "値引き", "有利", "48分"].contains(where: outside.contains), "社外に、自分たちだけの話を出さない")
    }
    let page = sale.document(for: .outside, parts: every)
    expect(page.internalNotes.isEmpty && page.headline == nil && page.place == nil && page.decisions.count == 1
      && page.decisions[0].details.isEmpty && page.askNext.count == 2, "PDFと画像にも、自分たちだけの話を出さない")
    expect(sale.text(for: .outside, form: .mail, parts: every).contains("教えていただきたいこと"), "社外には聞き方を変えて出す")
    expect(sale.text(for: .outside, form: .mail, parts: []).contains("ありがとうございました")
      && !sale.text(for: .attended, form: .mail, parts: every).contains("ありがとうございました"), "あいさつは社外のメールだけ")
    expect(!SummaryShare.Reader.allCases.contains { SummaryShare.parts(for: $0).contains(.internalNotes) }
      && !SummaryShare.parts(for: .outside).contains(.askNext), "自分のメモは、選ばない限り出さない")
    expect(sale.heldBack(for: .outside).count == 3, "出さなかった物を知らせる")
    expect(sale.text(for: .attended, form: .mail, parts: [.internalNotes]).contains("60万円"), "自分側には、選べば出せる")
    expect(sale.document(for: .absent, parts: [.decisions]).overview == nil, "切った物はPDFに入らない")
    for reader in SummaryShare.Reader.allCases { for form in SummaryShare.Form.allCases {
      let text = sale.text(for: reader, form: form, parts: every)
      expect(!["##", "**", "|", "memora"].contains(where: text.lowercased().contains), "記号とアプリの名前が入らない")
    } }
    let mail = meeting.text(for: .absent, form: .mail, parts: meeting.startingParts(for: .absent))
    expect(mail.components(separatedBy: "公開の日は、試した結果を見て決める").count == 2, "同じ文を2回出さない")
    expect(mail.contains("　→ 1/15 → 1/22 → 未定") && mail.contains("　→ 10人 → 5人"), "絵の中身が決まったことの下に入る")
    expect(mail.contains("・直す時間：3日"), "出てきた数も入る")
    let chat = meeting.text(for: .attended, form: .chat, parts: meeting.startingParts(for: .attended))
    expect(chat.contains("（1/15 → 1/22 → 未定）") && chat.count < 260, "チャットは短い")
    let plainNote = SummaryShare(title: "メモ", date: "12/30(水)", overview: "店の下見をした。")
    expect(plainNote.text(for: .attended, form: .mail, parts: plainNote.startingParts(for: .attended)).contains("下見"), "題名だけの物を送らない")

    // The same rules from a real note: its text, its lists and its memo.
    let note = Meeting(id: UUID(), title: "製品会議", createdAt: Date(timeIntervalSince1970: 1_798_592_400), duration: 2_880, source: .recording, status: .ready,
      summary: "公開の日を見直した。\n\n## 公開の日\n- 試してから決めたい\n- 公開の日は、試した結果を見て決める\n\n## 予算\n- **外に頼む**と早い", keyPoints: [], decisions: ["公開の日は、試した結果を見て決める"], openQuestions: ["予算"], transcript: [], notes: "- 部長には先に話しておく")
    let made = SummaryShare.make(meeting: note, tasks: [MemoraTask(id: UUID(), title: "案内の文を書く", meetingID: note.id, assignee: "田中", isCompleted: false)], date: "12/30(水)")
    expect(made.overview == "公開の日を見直した。" && made.topics.map(\.text) == ["公開の日", "予算"], "説明と話したことに分かれる")
    expect(made.topics[0].details == ["試してから決めたい"] && made.topics[1].details == ["外に頼むと早い"], "決まったことを、話したことで繰り返さない")
    expect(made.tasks.map(\.text) == ["田中：案内の文を書く"], "宿題に担当が付く")
    let mine = [MemoraTask(id: UUID(), title: "案を作る", meetingID: note.id, assignee: "自分", isCompleted: false)]
    expect(SummaryShare.make(meeting: note, tasks: mine, date: "", owner: "山田").tasks.map(\.text) == ["山田：案を作る"]
      && SummaryShare.make(meeting: note, tasks: mine, date: "").tasks.map(\.text) == ["自分：案を作る"], "自分の宿題は、相手にわかる名前で書く")
    // The picture on the cover: in a mail as words, on a page once, and gone
    // from both when its part is switched off.
    let sample = SummaryViewSamples.notes(now: Date(timeIntervalSince1970: 1_798_592_400)).first { $0.id == SummaryViewSamples.thirdID }!
    let full = SummaryShare.make(meeting: sample, tasks: [], date: "12/30(水)")
    let started = full.startingParts(for: .attended)
    expect(full.cover != nil && full.text(for: .attended, form: .mail, parts: started).contains("1月15日 → 1月22日 → 未定"), "表紙の絵の中身が、文面にも入る")
    let sheet = full.document(for: .attended, parts: started)
    expect(sheet.cover == full.cover && !sheet.decisions.contains { $0.view == full.cover } && !sheet.views.contains(full.cover!), "絵は表紙に1回だけ")
    expect(full.document(for: .attended, parts: [.tasks]).cover == nil && full.document(for: .outside, parts: [.decisions]).cover == nil, "切った時と社外の人には、表紙の絵も出さない")
    var wide = full
    let table = SummaryViewSamples.lists.first { !SummaryViewPlacement.fitsCover($0) }!
    wide.cover = table; wide.views = [table]
    expect(wide.document(for: .attended, parts: started.union([.changes])).views.contains(table), "表紙に入らない絵は、中身を落とさず下に書く")
    expect(made.internalNotes.map(\.text) == ["部長には先に話しておく"], "メモ欄は自分だけの物になる")
    for reader in SummaryShare.Reader.allCases {
      expect(!made.text(for: reader, form: .mail, parts: made.startingParts(for: reader)).contains("部長"), "メモ欄は、はじめは入らない")
    }
    if CommandLine.arguments.contains("-v") { print(mail, "\n=====\n", chat, "\n=====\n", sale.text(for: .outside, form: .mail, parts: every), "\n=====\n", made.text(for: .absent, form: .mail, parts: made.startingParts(for: .absent))) }
    print("SummaryShareChecks: passed (\(passed) checks)")
  }

  static func i(_ label: String? = nil, _ value: String? = nil, g: String? = nil, n: Double? = nil, s: Double? = nil, e: Double? = nil,
                u: String? = nil, note: String? = nil, st state: SummaryView.State? = nil) -> Item {
    Item(label: label, value: value, group: g, number: n, start: s, end: e, unit: u, note: note, state: state)
  }
  static let samples: [SummaryView] = [
    .init(kind: .dateMoved, title: "公開の日は、試した結果を見て決める", items: [i(nil, "1/15", st: .before), i(nil, "1/22", st: .before), i(nil, "未定", st: .now)]),
    .init(kind: .picked, title: "床は木に決まった", items: [i("木", st: .now), i("タイル", st: .rejected), i("コンクリート", note: "冷たい", st: .rejected)]),
    .init(kind: .stillOpen, title: "給料の幅が、まだ決まっていない", items: [i("給料の幅", note: "12/9から4回", st: .open)]),
    .init(kind: .countChanged, title: "試すのは5人に減らす", items: [i(n: 10, u: "人", st: .before), i(n: 5, u: "人", st: .now)]),
    .init(kind: .split, title: "2つに分けて考える", items: [i("アプリ", st: .before), i("iPhone版", note: "2月に出す", st: .now), i("Web版", st: .open)]),
    .init(kind: .stopped, title: "Web版は作らない", items: [i("Web版", st: .rejected)]),
    .init(kind: .returned, title: "看板は、最初の案に戻す", items: [i(nil, "案A", st: .before), i(nil, "案B", st: .rejected), i(nil, "案A", st: .now)]),
    .init(kind: .personChanged, title: "店は、佐藤さんが見る", items: [i(nil, "田中", st: .before), i(nil, "佐藤", st: .now)]),
    .init(kind: .comparison, title: "駅に近いのはB", items: [i("家賃", "9.2万円", g: "A", st: .now), i("駅から", "12分", g: "A"), i("家賃", "10.5万円", g: "B"), i("駅から", "4分", g: "B", st: .now)]),
    .init(kind: .beforeAfter, title: "あごの長さで、暗めに", items: [i(nil, "明るい茶", g: "色", st: .before), i(nil, "暗めの灰茶", g: "色", st: .now), i(nil, "肩", g: "長さ", st: .before), i(nil, "あご", g: "長さ", st: .now)]),
    .init(kind: .prosCons, title: "安くて早いが、外では使えない", items: [i(nil, "安い", g: "良い"), i(nil, "外で使えない", g: "困る")]),
    .init(kind: .forAgainst, title: "店を広げるのに、2人が賛成", items: [i("田中", g: "賛成"), i("佐藤", g: "賛成"), i("森", g: "反対")]),
    .init(kind: .plannedActual, title: "内装が、3日おくれている", items: [i("予定", g: "内装", n: 6, u: "日"), i("実際", g: "内装", n: 9, u: "日")]),
    .init(kind: .trend, title: "来客が、続けて増えた", items: [i("12/14", n: 95, u: "人"), i("12/21", n: 110, u: "人"), i("12/28", n: 138, u: "人", st: .now)]),
    .init(kind: .breakdown, title: "予算の半分は、場所代", items: [i("場所", n: 40, u: "万円"), i("食事", n: 24, u: "万円"), i("ほか", n: 16, u: "万円")]),
    .init(kind: .outOf, title: "7人が、値段で迷った", items: [i(n: 7, u: "人", st: .now), i(n: 10, u: "人", st: .before)]),
    .init(kind: .range, title: "180度より低いと生焼け", items: [i(s: 180, e: 190, u: "度", note: "25分、上の段で")]),
    .init(kind: .bigNumber, title: "電話の分を、手で入れ直している", items: [i("毎月", n: 40, u: "時間", st: .now)]),
    .init(kind: .remaining, title: "牛乳だけ、あと2本", items: [i("牛乳", n: 2, e: 14, u: "本", st: .alert), i("卵", n: 70, e: 100, u: "個")]),
    .init(kind: .ingredients, title: "30人分", items: [i("玉ねぎ", "12個"), i("塩", "40g")]),
    .init(kind: .timeBars, title: "煮る間に、皿を並べる", items: [i("煮る", n: 40, s: 25), i("皿を並べる", n: 15, s: 30)]),
    .init(kind: .dayFlow, title: "田村さんの家へ、もう一度", items: [i("9:10", "みなみ商店"), i("11:00", "田村さんの家", note: "留守", st: .alert)]),
    .init(kind: .monthDates, title: "1月に大事な日は2つ", items: [i("2027-01-08", "見積もり"), i("2027-01-15", "返事")]),
    .init(kind: .steps, title: "手袋を忘れない", items: [i(nil, "電源を切る"), i(nil, "手袋をする", st: .alert)]),
    .init(kind: .roles, title: "決めるのは高橋部長", items: [i("鈴木さん", "窓口の人"), i("高橋部長", "決める人", st: .now)]),
    .init(kind: .shares, title: "自分は案内だけ", items: [i(nil, "会場", g: "田中"), i(nil, "音", g: "田中"), i(nil, "案内", g: "自分")]),
    .init(kind: .wishes, title: "犬も泊まれる温泉をさがす", items: [i("父", "山が見える所"), i("母", "温泉")]),
    .init(kind: .peopleDay, title: "山田さんが、昼を半分残した", items: [i("朝", "全部", g: "山田さん", st: .done), i("昼", "半分", g: "山田さん", st: .alert), i("夕", g: "山田さん", st: .notSeen)]),
    .init(kind: .checkedSpots, title: "直すのは1か所", items: [i("玄関", st: .done), i("2階の配管", note: "ぬれている", st: .alert), i("屋上", note: "雨", st: .notSeen)]),
    .init(kind: .documents, title: "書類は、あと1枚", items: [i("定款", st: .done), i("印鑑証明", note: "1/8まで", st: .open)]),
    .init(kind: .makes, title: "植物は、光を使って養分を作る", items: [i("光", st: .before), i("水", st: .before), i("養分", st: .now)]),
    .init(kind: .causeChain, title: "原因は、古い処理の消し忘れ", items: [i(nil, "画面が止まった"), i(nil, "メモリが足りなくなった"), i(nil, "古い処理が残っていた", st: .now)]),
    .init(kind: .priority, title: "まず、通知が遅いのを直す", items: [i(nil, "通知が遅いのを直す", st: .now), i(nil, "字を大きくする")]),
    .init(kind: .flashcards, title: "覚えること", items: [i("どこで起きる", "葉緑体")]),
    .init(kind: .quote, title: "店を続けてきた話", items: [i("井上さん", "売れない日も、毎朝焼き続けました")])
  ]
  static let meeting = SummaryShare(title: "製品会議", date: "12/30(水)", place: "10:00から48分、田中・佐藤・鈴木",
    overview: "公開の日と、試してもらう人数を見直した。予算は決めず、次の会議に回した。", views: [],
    decisions: [.init(text: "公開の日は、試した結果を見て決める", details: ["理由：1/22のままだと、直す時間が3日しかない"], view: samples[0]),
      .init(text: "試すのは5人にする", details: ["理由：1月に時間を取れる人だけに頼む"], view: samples[3]),
      .init(text: "声の登録は、最初の画面で聞かない", details: ["理由：聞くことが多く、録音まで進めない人がいた"])],
    tasks: [.init(text: "佐藤：試す5人を選ぶ 1/6(水)まで"), .init(text: "田中：案内の文を書く 1/8(金)まで"), .init(text: "鈴木：予算の案を2つ作る 1/15(金)まで")],
    open: [.init(text: "予算。1/6(水)の会議で話す")],
    topics: [.init(text: "公開の日（20分）", details: ["田中：使ってもらってから決めたい", "佐藤：15日では直す時間が足りなかった", "2月の催しには間に合わなくてもよい"]),
      .init(text: "予算（12分）", details: ["外に頼むか、自分たちで作るかで金額が変わる"])],
    figures: [.init(label: "直す時間", value: "3日")])
}

/// Files are never read here.
enum MediaFiles {
  static func reference(for url: URL) -> String? { url.path }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
  static func resolve(_ reference: String) -> URL? { URL(fileURLWithPath: reference) }
}
