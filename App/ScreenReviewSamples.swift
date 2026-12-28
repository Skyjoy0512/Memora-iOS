import Foundation

/// Fixed identities keep an explicitly added display set removable and repeatable.
enum ScreenReviewSamples {
  static let spaceID = id(100)
  static let personID = id(101)
  static let extraPersonIDs = [id(102), id(103), id(104), id(105)]
  static let allPersonIDs = [personID] + extraPersonIDs
  static let historyID = id(501)
  static let stateMeetingIDs = Set((1...8).map(id))
  static let ordinaryMeetingIDs = Set((11...18).map(id))
  static let meetingIDs = stateMeetingIDs.union(ordinaryMeetingIDs)
  static let documentIDs = Set([id(401), id(402)])
  static let taskIDs = Set([id(301), id(302)])
  static let journalIDs = Set((201...216).map(id))

  static func id(_ value: Int) -> UUID {
    UUID(uuidString: "A8E50000-0000-4000-8000-" + String(format: "%012X", value))!
  }

  /// Fixed display-fixture date so review captures do not change with today's
  /// calendar or clock. These records are display samples, never real history.
  static let referenceDate: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    return calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 10, minute: 0))!
  }()

  static func meetings(at date: Date = referenceDate) -> [Meeting] {
    let states: [(String, MeetingStatus, [TranscriptSegment])] = [
      ("文字起こし前", .waitingForTranscription, []),
      ("要約前", .waitingForSummary, SampleContent.generatedTranscript),
      ("取り込み中", .importing(0.4), []),
      ("文字起こし中", .transcribing(0.35), Array(SampleContent.generatedTranscript.prefix(2))),
      ("要約中", .organizing("要約を作成しています"), SampleContent.generatedTranscript),
      ("要約済み", .ready, SampleContent.generatedTranscript),
      ("文字起こし失敗", .failed("文字起こしを完了できませんでした（表示用サンプル）。"), []),
      ("要約失敗", .partialFailure("要約を完了できませんでした（表示用サンプル）。文字起こしは残っています。"), SampleContent.generatedTranscript)
    ]
    let stateMeetings = states.enumerated().map { offset, state in
      var meeting = Meeting(id: id(offset + 1), title: "\(String(format: "%02d", offset + 1)) \(state.0)（サンプル）",
        createdAt: offset == 0 ? date : date.addingTimeInterval(-Double(offset) * 86_400 - 7_200), duration: 720,
        source: offset.isMultiple(of: 2) ? .importFile : .recording, status: state.1,
        summary: offset == 5 ? SummarizedAudioSample.make().summary : "",
        keyPoints: [], decisions: [], openQuestions: [], transcript: state.2, spaceID: spaceID)
      meeting.participantIDs = [personID]
      meeting.notes = "画面確認用の架空データです。音声ファイルは含みません。処理中の表示は固定され、音声処理やAI送信は開始しません。\n\n確認メモ：タイトル・日時・本文・下部のAsk AI入力欄を確認してください。"
      return meeting
    }
    return stateMeetings + ordinaryMeetings()
  }

  /// Ordinary meeting names and contents for the review set: eight meetings
  /// across three days, with five people. The numbered state records above stay
  /// available for checking waiting and failure screens.
  static func ordinaryMeetings() -> [Meeting] {
    let calendar = Calendar(identifier: .gregorian)
    let day1 = referenceDate
    let day2 = calendar.date(byAdding: .day, value: -1, to: referenceDate) ?? referenceDate
    let day3 = calendar.date(byAdding: .day, value: -2, to: referenceDate) ?? referenceDate
    let specs: [(id: Int, title: String, start: Date, duration: TimeInterval, summary: String, decision: String, question: String, participants: [UUID])] = [
      (11, "製品会議", day1.addingTimeInterval(-600), 2_460,
       "次の版で変える機能と、公開までの手順を話し合いました。まずは毎日の記録が軽くなることを優先し、設定項目は必要な人だけが開く形にします。",
       "録音開始までの操作を一つ減らす", "公開日の告知をどこで行うか", [personID, id(102), id(103)]),
      (12, "採用の相談", day1.addingTimeInterval(-1_800), 1_800,
       "募集職種の募集文と面接の流れを確認しました。現場の仕事が伝わる具体的なエピソードを先頭に置き、応募者が質問しやすい窓口を用意します。",
       "募集文を来週月曜に公開する", "面接担当の割り振りをどうするか", [id(102), id(104)]),
      (13, "店舗の打ち合わせ", day1.addingTimeInterval(-3_000), 2_040,
       "週末の混雑時間と在庫の確認方法について話しました。午後のピーク前に補充を終える手順にそろえ、不足しやすい商品を毎朝確認します。",
       "週末前の木曜日に在庫を確認する", "臨時スタッフの休憩場所をどうするか", [id(103), id(104), id(105)]),
      (14, "営業の定例", day2.addingTimeInterval(3_600), 2_220,
       "今週の商談状況と来週の訪問予定を共有しました。提案の初回は課題の確認に時間を使い、見積もりは次回までに用意する流れにします。",
       "初回訪問では見積もりを出さない", "地方の案件を誰が担当するか", [personID, id(103), id(105)]),
      (15, "予算の確認", day2.addingTimeInterval(1_500), 1_980,
       "来月の費用と制作費の内訳を見直しました。効果の確認できる施策から先に実行し、追加の依頼は月の半ばに一度まとめて判断します。",
       "追加費用は月の半ばにまとめて確認する", "撮影費用の上限をいくらにするか", [id(102), id(104), id(105)]),
      (16, "デザインの見直し", day2.addingTimeInterval(300), 2_520,
       "一覧画面の文字の大きさと余白を確認しました。情報を増やさずに読みやすくするため、見出しと説明の間隔をそろえ、操作は一か所にまとめます。",
       "一覧の行は二行までにする", "ダークでの写真の見え方をどうするか", [personID, id(102), id(104)]),
      (17, "開発の打ち合わせ", day3.addingTimeInterval(3_300), 2_580,
       "保存の仕組みと画面の読み込み順を確認しました。起動時は表示に必要な分だけを読み、残りは後から準備して、待っている間も画面が動かないようにします。",
       "起動時に全データを読み込まない", "古いデータの移行をいつ行うか", [personID, id(103), id(105)]),
      (18, "来月の打ち合わせ", day3.addingTimeInterval(1_800), 1_740,
       "来月の予定と担当を決めました。月初に全体の確認を置き、途中で増えた仕事は週の後半に調整します。休みの連絡は前日までに共有します。",
       "月初の月曜に全体確認を行う", "金曜の夕方の会議を残すか", [id(102), id(103), id(104), id(105)])
    ]
    return specs.map { spec in
      var meeting = Meeting(
        id: id(spec.id), title: spec.title, createdAt: spec.start, duration: spec.duration,
        source: .recording, status: .ready, summary: spec.summary,
        keyPoints: ["担当者と期限を確認し、次の会議で進み具合を共有する"],
        decisions: [spec.decision], openQuestions: [spec.question],
        transcript: [
          TranscriptSegment(id: UUID(), speaker: "田中（サンプル）", speakerIsCertain: true, timestamp: 12,
            text: "今日は「\(spec.title)」について、決めることと次にやることを整理します。"),
          TranscriptSegment(id: UUID(), speaker: "自分", speakerIsCertain: true, timestamp: 48,
            text: spec.summary),
          TranscriptSegment(id: UUID(), speaker: "佐藤（サンプル）", speakerIsCertain: true, timestamp: 96,
            text: "決まったことは「\(spec.decision)」です。残る点として「\(spec.question)」があります。")
        ],
        spaceID: spaceID, audioURL: nil
      )
      meeting.participantIDs = spec.participants
      meeting.notes = "打ち合わせ用のサンプルメモです。決まったことと、次に確認することを残しています。"
      return meeting
    }
  }

  static func people() -> [Person] {
    [
      Person(id: personID, name: "田中（サンプル）", note: "画面確認用の架空の人物です。", contactIdentifier: nil),
      Person(id: id(102), name: "佐藤（サンプル）", note: "製品会議とデザインの担当です。", contactIdentifier: nil),
      Person(id: id(103), name: "鈴木（サンプル）", note: "店舗と営業の相談役です。", contactIdentifier: nil),
      Person(id: id(104), name: "高橋（サンプル）", note: "採用と予算の担当です。", contactIdentifier: nil),
      Person(id: id(105), name: "伊藤（サンプル）", note: "開発と店舗の担当です。", contactIdentifier: nil)
    ]
  }

  static func journal(for meetings: [Meeting]) -> [LifeLogEntry] {
    meetings.enumerated().map { offset, meeting in
      LifeLogEntry(id: id(201 + offset), createdAt: meeting.createdAt, title: meeting.title,
        summary: "画面確認用のサンプルです。記録を開いて要約・文字起こし・ノートを確認できます。",
        source: .iphone, meetingID: meeting.id, kind: .event, eventDate: meeting.createdAt)
    }
  }

  static func tasks(at date: Date = referenceDate) -> [MemoraTask] {
    [MemoraTask(id: id(301), title: "サンプル：文字起こしと要約の画面を確認する", meetingID: id(6),
      assignee: "自分", dueDate: date, isCompleted: false),
     MemoraTask(id: id(302), title: "サンプル：一覧の読みやすさを確認する", meetingID: id(6),
      assignee: nil, dueDate: nil, isCompleted: true)]
  }

  static func documents(at date: Date = referenceDate) -> [MemoraDocument] {
    [MemoraDocument(id: id(401), title: "画面確認の資料（サンプル）", kind: .document,
      markdown: "# 画面確認\n\n表示用の架空資料です。AIで生成した結果ではありません。\n\n## 確認する画面\n\n- 文字起こし前・要約前\n- 処理中・失敗・要約済み\n- ジャーナル・タスク・資料\n\n| 項目 | 確認内容 |\n| --- | --- |\n| 文字 | 折り返しと行間 |\n| 操作 | 下部の入力欄とメニュー |", spaceID: spaceID,
      createdAt: date, updatedAt: date),
     MemoraDocument(id: id(402), title: "画面確認のスライド（サンプル）", kind: .slides,
      slides: [DocumentSlide(title: "画面確認用サンプル", bullets: [], notes: "架空の表示データです。"),
        DocumentSlide(title: "状態別の記録", bullets: ["文字起こし前・要約前", "処理中・失敗・完了"], notes: "実際の処理は開始しません。")], spaceID: spaceID,
      createdAt: date, updatedAt: date)]
  }

  static func history(at date: Date = referenceDate) -> AIConversationEntry {
    AIConversationEntry(id: historyID, question: "画面確認用の会話（サンプル）",
      answer: "これは表示確認用に用意した架空の回答です。AIへの送信は行っていません。\n\n文字起こし前・要約前・処理中・失敗・完了の記録を、ライブラリやフォルダから開いて確認できます。",
      scopeLabel: "画面確認（サンプル）", engineLabel: "表示用サンプル・AI未使用", createdAt: date)
  }
}
