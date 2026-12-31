#if DEBUG
import Foundation

/// One example of each picture, and one note that uses them, for screenshots
/// and checks. Every item carries words that prove it, so the examples pass
/// the same check as a real summary. Release builds never contain them.
enum SummaryViewSamples {
  private typealias Item = SummaryView.Item

  private static func item(_ quote: String, label: String? = nil, value: String? = nil, group: String? = nil, number: Double? = nil,
                           start: Double? = nil, end: Double? = nil, unit: String? = nil, note: String? = nil,
                           state: SummaryView.State? = nil) -> Item {
    Item(label: label, value: value, group: group, number: number, start: start, end: end, unit: unit, note: note,
         state: state, sourceSegmentID: "見本", quote: quote)
  }

  /// The words the examples are checked against.
  static func sources(for view: SummaryView) -> [SummaryViewValidator.Source] {
    [.init(id: "見本", text: view.items.compactMap(\.quote).joined(separator: "\n"))]
  }

  static let all: [SummaryView] = changes + numbers + people + lists

  static let changes: [SummaryView] = [
    SummaryView(kind: .dateMoved, title: "公開の日は、試した結果を見て決める", topic: "公開の日", items: [
      item("公開は1月15日の予定でした", value: "1月15日", state: .before),
      item("1月22日に延ばしていました", value: "1月22日", state: .before),
      item("日はいったん決めずに", value: "未定", state: .now)]),
    SummaryView(kind: .picked, title: "床は木に決まった", topic: "床", items: [
      item("床は木にしましょう", label: "木", state: .now),
      item("タイルは冷たいので", label: "タイル", state: .rejected),
      item("コンクリートは重いので", label: "コンクリート", state: .rejected)]),
    SummaryView(kind: .stillOpen, title: "給料の幅が、まだ決まっていない", topic: "給料の幅", items: [
      item("給料の幅は何万円にするか、また話しましょう", label: "給料の幅", unit: "万円", state: .open)]),
    SummaryView(kind: .countChanged, title: "試すのは10人から5人に減らす", topic: "試す人数", items: [
      item("試す人は10人の予定", number: 10, unit: "人", state: .before),
      item("5人に減らしましょう", number: 5, unit: "人", state: .now)]),
    SummaryView(kind: .split, title: "iPhone版とWeb版を分けて考える", topic: "アプリ", items: [
      item("アプリの出し方ですが", label: "アプリ", state: .before),
      item("iPhone版は2月に出す", label: "iPhone版", note: "2月に出す", state: .now),
      item("Web版はまだ決めない", label: "Web版", note: "まだ決めない", state: .open)]),
    SummaryView(kind: .stopped, title: "Web版は作らない", topic: "Web版", items: [
      item("Web版はやめましょう", label: "Web版", state: .rejected)]),
    SummaryView(kind: .returned, title: "看板は、最初の案に戻す", topic: "看板", items: [
      item("最初は案Aでした", label: "案A", state: .before),
      item("案Bは夜に読みにくい", label: "案B", state: .rejected),
      item("案Aに戻しましょう", label: "案A", state: .now)]),
    SummaryView(kind: .personChanged, title: "店は、佐藤さんが見る", topic: "店の担当", items: [
      item("今までは田中さんが見ていました", label: "田中", state: .before),
      item("1月から佐藤さんにお願いします", label: "佐藤", state: .now)])
  ]

  static let numbers: [SummaryView] = [
    SummaryView(kind: .trend, title: "来客が、3週続けて増えた", items: [
      item("12月7日の週は82人、3週で増えました", label: "12/7", number: 82, unit: "人"),
      item("12月14日の週は95人", label: "12/14", number: 95, unit: "人"),
      item("12月21日の週は110人", label: "12/21", number: 110, unit: "人"),
      item("12月28日の週は138人", label: "12/28", number: 138, unit: "人", state: .now)]),
    SummaryView(kind: .breakdown, title: "予算の半分は、場所代", items: [
      item("場所が40万円", label: "場所", number: 40, unit: "万円"),
      item("食事が24万円", label: "食事", number: 24, unit: "万円"),
      item("ほかで16万円", label: "ほか", number: 16, unit: "万円")]),
    SummaryView(kind: .outOf, title: "7人が、値段で迷った", items: [
      item("7人が値段で迷った", number: 7, unit: "人", state: .now),
      item("10人に聞いて", number: 10, unit: "人", state: .before)]),
    SummaryView(kind: .range, title: "180度より低いと生焼け", items: [
      item("180度から190度で焼いて。180度より低いと生焼けです", start: 180, end: 190, unit: "度", note: "上の段で焼く")]),
    SummaryView(kind: .bigNumber, title: "申し込みまで、あと12日", items: [
      item("申し込みまであと12日です", label: "残りは写真だけ", number: 12, unit: "日", state: .now)]),
    SummaryView(kind: .remaining, title: "牛乳だけ、あと2本", items: [
      item("牛乳はあと2本、いつもは12本", label: "牛乳", number: 2, end: 12, unit: "本", state: .alert),
      item("卵は70個、いっぱいで100個", label: "卵", number: 70, end: 100, unit: "個"),
      item("砂糖は4kg、いっぱいで10kg", label: "砂糖", number: 4, end: 10, unit: "kg")]),
    SummaryView(kind: .plannedActual, title: "内装に、予定より3日多くかかった", items: [
      item("電気は予定5日、実際も5日", label: "予定", group: "電気", number: 5, unit: "日"),
      item("電気は予定5日、実際も5日", label: "実際", group: "電気", number: 5, unit: "日"),
      item("内装は予定6日が9日、3日多い", label: "予定", group: "内装", number: 6, unit: "日"),
      item("内装は予定6日が9日、3日多い", label: "実際", group: "内装", number: 9, unit: "日")]),
    SummaryView(kind: .timeBars, title: "煮る間に、皿を並べる", items: [
      item("切るのに10分", label: "切る", number: 10, start: 0),
      item("炒めて15分", label: "炒める", number: 15, start: 10),
      item("40分煮ます", label: "煮る", number: 40, start: 25, state: .now),
      item("その間に15分で皿を並べて", label: "皿を並べる", number: 15, start: 30),
      item("20分冷まします", label: "冷ます", number: 20, start: 65)])
  ]

  static let people: [SummaryView] = [
    SummaryView(kind: .roles, title: "決めるのは高橋部長", items: [
      item("鈴木さんが窓口です", label: "鈴木", value: "窓口の人"),
      item("森さんが使います", label: "森", value: "使う人"),
      item("最後は高橋部長が決めます", label: "高橋部長", value: "決める人", state: .now)]),
    SummaryView(kind: .shares, title: "自分は案内だけ", items: [
      item("田中さんは会場と音", value: "会場", group: "田中"), item("田中さんは会場と音", value: "音", group: "田中"),
      item("佐藤さんは料理と花", value: "料理", group: "佐藤"), item("佐藤さんは料理と花", value: "花", group: "佐藤"),
      item("案内は私が", value: "案内", group: "自分", state: .now)]),
    SummaryView(kind: .wishes, title: "犬も泊まれる温泉をさがす", items: [
      item("山が見える所がいい", label: "父", value: "山が見える所"), item("温泉がいい", label: "母", value: "温泉"),
      item("犬も一緒に行きたい", label: "妹", value: "犬も一緒に")]),
    SummaryView(kind: .forAgainst, title: "店を広げるのに、3人が賛成", items: [
      item("田中さんは賛成", label: "田中", group: "賛成"), item("佐藤さんも賛成", label: "佐藤", group: "賛成"),
      item("森さんも賛成です、これで3人", label: "森", group: "賛成"), item("高橋さんは反対", label: "高橋", group: "反対")]),
    SummaryView(kind: .peopleDay, title: "山田さんが、昼を半分残した", items: [
      item("佐々木さんは朝も昼も全部", label: "朝", value: "全部", group: "佐々木さん"),
      item("佐々木さんは朝も昼も全部", label: "昼", value: "全部", group: "佐々木さん"),
      item("山田さんは朝は全部、昼は半分", label: "朝", value: "全部", group: "山田さん"),
      item("山田さんは朝は全部、昼は半分", label: "昼", value: "半分", group: "山田さん", state: .alert),
      item("山田さんの夕食はまだ", label: "夕", group: "山田さん", state: .notSeen)])
  ]

  static let lists: [SummaryView] = [
    SummaryView(kind: .comparison, title: "駅に近いのはB、安いのはA", items: [
      item("Aは家賃9.2万円", label: "家賃", value: "9.2万円", group: "A", state: .now), item("Bは10.5万円", label: "家賃", value: "10.5万円", group: "B"),
      item("Aは駅から12分", label: "駅から", value: "12分", group: "A"), item("Bは4分", label: "駅から", value: "4分", group: "B", state: .now)]),
    SummaryView(kind: .beforeAfter, title: "あごの長さで、暗めに", items: [
      item("前は明るい茶でした", value: "明るい茶", group: "色", state: .before), item("今回は暗めの灰茶で", value: "暗めの灰茶", group: "色", state: .now),
      item("前は肩まで", value: "肩", group: "長さ", state: .before), item("今回はあごの長さに", value: "あご", group: "長さ", state: .now)]),
    SummaryView(kind: .prosCons, title: "安くて早いが、外では使えない", items: [
      item("すぐ使えるし", value: "すぐ使える", group: "良い"), item("安い", value: "安い", group: "良い"),
      item("字が小さい", value: "字が小さい", group: "困る"), item("外で使えない", value: "外で使えない", group: "困る")]),
    SummaryView(kind: .ingredients, title: "30人分の材料", items: [
      item("30人分で玉ねぎ12個", label: "玉ねぎ", value: "12個"), item("肉3kg", label: "肉", value: "3kg"),
      item("水6L", label: "水", value: "6L"), item("塩40g", label: "塩", value: "40g")]),
    SummaryView(kind: .dayFlow, title: "田村さんの家へ、もう一度", items: [
      item("7時30分に倉庫を出て", label: "7:30", value: "倉庫を出る"), item("9時10分にみなみ商店へ届けた", label: "9:10", value: "みなみ商店", note: "届けた"),
      item("11時00分の田村さんは留守", label: "11:00", value: "田村さんの家", note: "留守", state: .alert)]),
    SummaryView(kind: .monthDates, title: "1月に大事な日は3つ", items: [
      item("見積もりは1月8日", label: "2027-01-08", value: "見積もり"), item("返事は15日", label: "2027-01-15", value: "返事"),
      item("契約は29日", label: "2027-01-29", value: "契約")]),
    SummaryView(kind: .steps, title: "手袋を忘れない", items: [
      item("電源を切る", value: "電源を切る"), item("手袋をする、これを忘れやすい", value: "手袋をする", state: .alert),
      item("ふたを外す", value: "ふたを外す"), item("古い物と替える", value: "古い物と替える")]),
    SummaryView(kind: .checkedSpots, title: "直すのは1か所", items: [
      item("玄関、よし", label: "玄関", state: .done), item("階段、よし", label: "階段", state: .done),
      item("この1か所、2階の配管は直す", label: "2階の配管", state: .alert), item("屋上は雨でやめた", label: "屋上", state: .notSeen)]),
    SummaryView(kind: .documents, title: "書類は、あと1枚", items: [
      item("定款はあります", label: "定款", state: .done), item("申込書もあります", label: "申込書", state: .done),
      item("印鑑証明の1枚がまだ", label: "印鑑証明", state: .open)]),
    SummaryView(kind: .makes, title: "植物は、光を使って養分を作る", items: [
      item("光と水と", label: "光", state: .before), item("光と水と", label: "水", state: .before),
      item("二酸化炭素から", label: "二酸化炭素", state: .before), item("養分と", label: "養分", state: .now), item("酸素ができる", label: "酸素", state: .now)]),
    SummaryView(kind: .causeChain, title: "原因は、古い処理の消し忘れ", items: [
      item("画面が止まった", label: "画面が止まった", state: .before), item("空きがなくなった", label: "空きがなくなった", state: .before),
      item("古い処理が消えていなかった", label: "古い処理が消えていなかった", state: .now)]),
    SummaryView(kind: .priority, title: "まず、通知が遅いのを直す", items: [
      item("まず通知が遅いのを直す", value: "通知が遅いのを直す"), item("次に字を大きくする", value: "字を大きくする"),
      item("色は最後", value: "色を選べるようにする")]),
    SummaryView(kind: .flashcards, title: "隠して確かめる", items: [
      item("葉緑体で起きます", label: "どこで起きる？", value: "葉緑体"), item("夜は酸素を吸っています", label: "夜は何を吸う？", value: "酸素")]),
    SummaryView(kind: .quote, title: "店を続けてきた話", items: [
      item("売れない日も、毎朝焼き続けました", label: "井上さん", value: "売れない日も、毎朝焼き続けました")])
  ]

  // MARK: - A whole note

  static let thirdID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F003")!
  static let secondID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F002")!
  static let firstID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F001")!
  static let spaceID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000C010")!
  static let samplePeople = [
    Person(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000C001")!, name: "田中"),
    Person(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000C002")!, name: "佐藤"),
    Person(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000C003")!, name: "自分")
  ]
  static let sampleTasks: [MemoraTask] = {
    func due(_ month: Int, _ day: Int) -> Date {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
      return calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: 9)) ?? .now
    }
    return [
      MemoraTask(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000D001")!, title: "予算の案を2つ作る",
                 meetingID: thirdID, dueDate: due(1, 15), isCompleted: false, ownedByMe: true),
      MemoraTask(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000D002")!, title: "試す5人を選ぶ",
                 meetingID: thirdID, assignee: "佐藤", dueDate: due(1, 6), isCompleted: false, ownedByMe: false),
      MemoraTask(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000D003")!, title: "案内の文を書く",
                 meetingID: thirdID, assignee: "田中", dueDate: due(1, 8), isCompleted: false, ownedByMe: false)
    ]
  }()

  /// The same meeting three times, newest first.
  static func notes(now: Date) -> [Meeting] {
    let day: TimeInterval = 86_400
    var latest = Meeting(id: thirdID, title: "製品会議", createdAt: now, duration: 2_880, source: .recording, status: .ready,
      summary: """
      1月22日の公開は、直す時間が3日しかないため取りやめた。先に5人に使ってもらい、直す量を見てから日を決める。予算は案が2つそろってから、次の会議で話す。

      ## 公開の日
      - 田中：使ってもらってから、日を決めたい
        - 理由：15日の時は、直す時間が足りなかった
      - 佐藤：2月10日の催しには、間に合えば出す

      ## 試す人
      - 佐藤：10人のうち、1月に空いているのは5人
      - 自分：お店で使う人を2人は入れたい

      ## 予算
      - 田中：外に頼むと早いが、高い
      - 自分：自分たちで作る案も出して、くらべたい
      """,
      keyPoints: [], decisions: ["公開の日は、試した結果を見て決める", "試すのは5人にする", "声の登録は、最初の画面で聞かない"],
      openQuestions: ["予算"], transcript: [], spaceID: nil, audioURL: nil)
    let lines: [(String, String, TimeInterval, String)] = [
      ("1", "田中", 18, "公開は1月15日の予定でした。直す時間が足りなくて、1月22日に延ばしていました。"),
      ("2", "田中", 760, "22日でも直す時間が3日しかありません。日はいったん決めずに、試した結果を見て決めましょう。"),
      ("3", "佐藤", 845, "2月10日の催しには間に合わなくてもかまいません。間に合えば出します。"),
      ("4", "佐藤", 1_338, "試す人は10人の予定でしたが、1月に時間を取れる5人に減らしましょう。"),
      ("5", "自分", 1_830, "予算は、外に頼む案と自分たちで作る案の2つを出して、次の会議で話しましょう。"),
      ("6", "田中", 2_650, "声の登録は、最初の画面では聞かないことにします。録音まで進めない人がいました。話した人を直す時に聞きます。")
    ]
    latest.transcript = lines.map { line in
      TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-0000000000A\(line.0)")!, speaker: line.1, speakerIsCertain: true,
                        timestamp: line.2, text: line.3)
    }
    latest.spaceID = spaceID
    latest.participantIDs = samplePeople.map(\.id)
    let ids = latest.transcript.map(\.id.uuidString)
    func proof(_ line: Int, _ quote: String) -> [SummaryKnowledge.Reference] { [.init(sourceSegmentID: ids[line - 1], quote: quote)] }
    func fact(_ id: String, _ category: SummaryKnowledge.Category, _ content: String, _ topic: String, _ related: [String],
              _ proof: [SummaryKnowledge.Reference]) -> SummaryKnowledge.Fact {
      .init(id: id, category: category, content: content, status: .confirmed, relatedTopicID: topic, relatedFactIDs: related, sourceReferences: proof)
    }
    let knowledge = SummaryKnowledge(contentType: .meeting,
      topics: [.init(id: "t1", title: "公開の日"), .init(id: "t2", title: "試す人"), .init(id: "t3", title: "予算")],
      facts: [
        fact("f1", .decision, latest.decisions[0], "t1", ["f2", "f3"], proof(2, "試した結果を見て決めましょう")),
        fact("f2", .rationale, "直す時間が3日しか取れない", "t1", [], proof(2, "直す時間が3日しかありません")),
        fact("f3", .constraint, "2月の催しには間に合わなくてもよい", "t1", [], proof(3, "間に合わなくてもかまいません")),
        fact("f4", .decision, latest.decisions[1], "t2", ["f5"], proof(4, "5人に減らしましょう。")),
        fact("f5", .rationale, "1月に時間を取れる人だけに頼む", "t2", [], proof(4, "1月に時間を取れる5人")),
        fact("f6", .decision, latest.decisions[2], "t1", ["f7", "f8"], proof(6, "最初の画面では聞かないことにします")),
        fact("f7", .rationale, "録音まで進めない人がいた", "t1", [], proof(6, "録音まで進めない人がいました")),
        fact("f8", .alternative, "話した人を直す時に聞く", "t1", [], proof(6, "話した人を直す時に聞きます")),
        fact("f9", .openQuestion, "予算", "t3", ["f10"], proof(5, "次の会議で話しましょう")),
        fact("f10", .constraint, "案が2つそろってから話す", "t3", [], proof(5, "案の2つを出して"))
      ])
    func said(_ line: Int, _ quote: String, _ item: SummaryView.Item) -> SummaryView.Item {
      var item = item
      item.sourceSegmentID = ids[line - 1]
      item.quote = quote
      return item
    }
    let presentation = SummaryPresentation(sceneID: "market.regular", line: "公開の日は、試した結果を見て決める", note: "5人に使ってもらい、直す量を見てから決める",
      views: [
        SummaryView(kind: .dateMoved, title: "公開の日は、試した結果を見て決める", topic: "公開の日", items: [
          said(1, "公開は1月15日の予定", .init(value: "1月15日", state: .before)),
          said(1, "1月22日に延ばして", .init(value: "1月22日", state: .before)),
          said(2, "日はいったん決めずに", .init(value: "未定", state: .now))]),
        SummaryView(kind: .countChanged, title: "試すのは10人から5人に減らす", topic: "試す人数", items: [
          said(4, "試す人は10人の予定", .init(number: 10, unit: "人", state: .before)),
          said(4, "5人に減らしましょう", .init(number: 5, unit: "人", state: .now))])
      ],
      figures: [
        said(2, "直す時間が3日しか", .init(label: "直す時間", value: "3日")), said(4, "5人に減らしましょう", .init(label: "試す人", value: "5人")),
        said(3, "2月10日の催し", .init(label: "催し", value: "2月10日")), said(5, "作る案の2つ", .init(label: "予算の案", value: "2つ"))
      ])
    latest = stored(latest, knowledge: knowledge, presentation: presentation)

    func earlier(_ id: UUID, _ days: Double, _ line: String, _ value: String, before: String?) -> Meeting {
      let words = [before.map { "公開は\($0)の予定でしたが" }, "公開は\(value)にしましょう"].compactMap { $0 }.joined(separator: "、")
      let segment = TranscriptSegment(id: id, speaker: "田中", speakerIsCertain: true, timestamp: 30, text: words)
      let items = [before.map { SummaryView.Item(value: $0, state: .before, sourceSegmentID: id.uuidString, quote: "公開は\($0)の予定") },
                   SummaryView.Item(value: value, state: .now, sourceSegmentID: id.uuidString, quote: "公開は\(value)にしましょう")].compactMap { $0 }
      var note = Meeting(id: id, title: "製品会議", createdAt: now.addingTimeInterval(-days * day), duration: 2_400, source: .recording, status: .ready,
        summary: "公開の日を話した。\(line)。", keyPoints: [], decisions: [line], openQuestions: [], transcript: [segment], spaceID: nil, audioURL: nil)
      note.spaceID = spaceID
      note.participantIDs = samplePeople.map(\.id)
      let views = items.count > 1 ? [SummaryView(kind: .dateMoved, title: line, topic: "公開の日", items: items)] : []
      return stored(note, knowledge: nil, presentation: SummaryPresentation(line: line, views: views))
    }
    return [latest, earlier(secondID, 7, "公開は1月22日に延ばす", "1月22日", before: "1月15日"),
            earlier(firstID, 14, "公開は1月15日にする", "1月15日", before: nil)]
  }

  private static func stored(_ note: Meeting, knowledge: SummaryKnowledge?, presentation: SummaryPresentation) -> Meeting {
    var note = note
    var version = TemplateSummary.snapshot(record: note, templateID: nil, preferences: SummaryPreferences(), modelInfo: "見本", knowledge: knowledge)
    version.id = note.id
    version.presentation = presentation
    note.summaryVersions = [version]
    note.activeSummaryVersionID = version.id
    return note
  }
}
#endif
