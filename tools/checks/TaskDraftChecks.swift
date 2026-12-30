import Foundation

@main
enum TaskDraftChecks {
  static func main() {
    planner()
    enginePolicy()
    prompt()
    parser()
    preferences()
    print("TaskDraftChecks: passed (which steps get a draft, limits, prompt room, outline to slides, choice and monthly count)")
  }

  private static func planner() {
    func expect(_ title: String, _ kind: MemoraDocumentKind?) {
      let found = TaskDraftPlanner.kind(title: title)
      precondition(found == kind, "\(title): \(String(describing: found))")
    }
    for title in ["試し方を、部長に見せて決める", "役員会議で提案する", "顧客に新しい料金を説明する", "提案のスライドを作る",
                  "発表の準備をする", "会議の資料を用意する", "1月の説明資料をまとめる"] { expect(title, .slides) }
    for title in ["試用の5人に、案内文を送る", "お詫びのメールを書く", "質問の一覧を作る", "手順書をまとめる",
                  "予算の案を2つ用意する", "参加者に日程を案内して送る", "募集の文面を考える", "先方へ報告書を提出する"] { expect(title, .document) }
    for title in ["棚の写真を撮る", "佐藤さんに電話する", "会議室を予約する", "見積もりを確認する", "資料を読む", "資料を受け取る",
                  "牛乳を買う", "候補の3人に連絡する", "展示会に参加する", "", "倉庫を片付ける"] { expect(title, nil) }

    let near = Date(timeIntervalSince1970: 1_000), far = Date(timeIntervalSince1970: 9_000)
    let steps = [
      TaskDraftPlanner.Candidate(id: UUID(), title: "手順書を作る", detail: "", dueDate: nil),
      TaskDraftPlanner.Candidate(id: UUID(), title: "写真を撮る", detail: "", dueDate: near),
      TaskDraftPlanner.Candidate(id: UUID(), title: "案内文を書く", detail: "", dueDate: far),
      TaskDraftPlanner.Candidate(id: UUID(), title: "部長に見せる", detail: "", dueDate: near),
    ]
    precondition(TaskDraftPlanner.choose(steps, existing: 0).map(\.title) == ["部長に見せる", "案内文を書く"])
    precondition(TaskDraftPlanner.choose(steps, existing: 1).count == 1)
    precondition(TaskDraftPlanner.choose(steps, existing: 2).isEmpty)
  }


  private static func enginePolicy() {
    // A record that may not leave the iPhone never uses the cloud, even when
    // the cloud is selected; an available on-device model may still write it.
    precondition(TaskDraftEnginePolicy.choose(configurationUsesCloud: true, cloudAllowed: true,
      onDeviceAvailable: false) == .cloud)
    precondition(TaskDraftEnginePolicy.choose(configurationUsesCloud: true, cloudAllowed: false,
      onDeviceAvailable: true) == .onDevice)
    precondition(TaskDraftEnginePolicy.choose(configurationUsesCloud: true, cloudAllowed: false,
      onDeviceAvailable: false) == .unavailable)
    precondition(TaskDraftEnginePolicy.choose(configurationUsesCloud: false, cloudAllowed: true,
      onDeviceAvailable: true) == .onDevice)
    precondition(TaskDraftEnginePolicy.choose(configurationUsesCloud: false, cloudAllowed: false,
      onDeviceAvailable: false) == .unavailable)
  }

  private static func prompt() {
    let material = TaskDraftPrompt.Material(taskTitle: "部長に見せる", due: "1/8", meetingTitle: "製品会議", meetingDate: "12/29",
      summary: String(repeating: "要約の文。", count: 900), decisions: ["5人に試してもらう"], openQuestions: ["公開の日"],
      background: ["決定 12/1 発売: 春"], previousTitle: "春の企画", previousBody: "# 表紙")
    for limit in [600, 2_000, 6_000, 24_000] {
      let text = TaskDraftPrompt.text(material, limit: limit)
      precondition(text.count <= limit && text.contains("部長に見せる") && text.contains("5人に試してもらう"))
    }
    precondition(TaskDraftPrompt.text(material, limit: 24_000).contains("春の企画"))
    let lines = TaskDraftPrompt.spokenLines(about: "棚の位置を部長に見せる", in: [
      ("話者", "今日はありがとうございます"), ("話者", "棚の位置は入口の右がいい"), ("話者", "部長に見せる前に直そう"), ("話者", "次の話です"),
    ], maximumCharacters: 60)
    precondition(lines.contains { $0.contains("棚の位置") } && lines.joined().count <= 60)
    precondition(TaskDraftPrompt.instructions(for: .slides).contains("質問を返しません"))
  }

  private static func parser() {
    let outline = """
    ```
    # まず5人に試してもらう
    - 部長に、始める許可をもらう
    > はじめに結論を話す
    # 長く持つと、手が疲れる
    - 5人のうち3人：持ち手が太いと答えた
    - 時間：30分を過ぎると疲れる
    # 1月から順に進める
    - 1月第2週：5人に渡す
    - 1月末：声をまとめる
    - 2月：公開の日を決める
    # 気をつけること
    - 費用：（要確認：部品の値段）
    - 時間：春に間に合わせる
    - 人：社内2人と社外3人
    - 形：持ち手だけ変える
    - 色：変えない
    # 決めてほしいこと
    - 持ち手を細くしてよいか：1/8までに
    ```
    """
    guard let deck = TaskDraftParser.document(from: outline, kind: .slides, fallbackTitle: "宿題") else { preconditionFailure("deck") }
    precondition(deck.title == "まず5人に試してもらう" && deck.slides.count == 5)
    precondition(deck.slides.map { $0.composition?.layout } == [.b01, .b08, .b05, .m01, .m35], "\(deck.slides.map { $0.composition?.layout.rawValue ?? "-" })")
    precondition(deck.slides[0].composition?.subtitle == "部長に、始める許可をもらう" && deck.slides[0].notes == "はじめに結論を話す")
    precondition(deck.slides[1].composition?.items?.first?.heading == "5人のうち3人")
    precondition(deck.slides.allSatisfy { !PresentationValidator.issues(for: $0).contains(where: \.isError) })

    let long = "# 表紙\n- a\n# " + String(repeating: "長い題名", count: 40) + "\n- " + String(repeating: "とても長い説明", count: 80) + "\n- b：c\n# 終わり\n- 決める：d"
    let wide = TaskDraftParser.document(from: long, kind: .slides, fallbackTitle: "宿題")
    precondition(wide?.slides.allSatisfy { !PresentationValidator.issues(for: $0).contains(where: \.isError) } == true)
    precondition(TaskDraftParser.document(from: "わかりません", kind: .slides, fallbackTitle: "宿題") == nil)

    let letter = TaskDraftParser.document(from: "# 試用のお願い\n\n田中さま\n\n1月第2週から、使い心地を教えてください。", kind: .document, fallbackTitle: "宿題")
    precondition(letter?.title == "試用のお願い" && letter?.markdown.hasPrefix("田中さま") == true)
    precondition(TaskDraftParser.document(from: "1月第2週から、使い心地を教えてください。よろしくお願いします。", kind: .document, fallbackTitle: "宿題")?.title == "宿題")
    precondition(TaskDraftParser.document(from: "短い", kind: .document, fallbackTitle: "宿題") == nil)

    // A document saved before drafts existed still opens.
    let old = MemoraDocument(title: "前の文書", kind: .document, markdown: "本文")
    var object = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
    object.removeValue(forKey: "draftOrigin")
    let restored = try! JSONDecoder().decode(MemoraDocument.self, from: JSONSerialization.data(withJSONObject: object))
    precondition(restored.draftOrigin == nil && !restored.isUntouchedDraft)
  }

  private static func preferences() {
    let name = "memora.taskDraftChecks"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    precondition(TaskDraftPreferences.choice(defaults) == .undecided && TaskDraftPreferences.limit(defaults) == 30)
    TaskDraftPreferences.setChoice(.on, defaults: defaults)
    precondition(TaskDraftPreferences.choice(defaults) == .on)
    defaults.set(10, forKey: TaskDraftPreferences.monthlyLimitKey)
    let now = Date(timeIntervalSince1970: 1_798_000_000)
    for _ in 0..<10 {
      precondition(TaskDraftPreferences.hasRoom(now: now, defaults: defaults))
      TaskDraftPreferences.countOne(now: now, defaults: defaults)
    }
    precondition(!TaskDraftPreferences.hasRoom(now: now, defaults: defaults))
    precondition(TaskDraftPreferences.hasRoom(now: now.addingTimeInterval(40 * 86_400), defaults: defaults))
    let id = UUID()
    TaskDraftPreferences.decline(id, defaults: defaults)
    precondition(TaskDraftPreferences.isDeclined(id, defaults: defaults) && !TaskDraftPreferences.isDeclined(UUID(), defaults: defaults))
    defaults.removePersistentDomain(forName: name)
  }
}
