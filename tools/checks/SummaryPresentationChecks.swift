import Foundation

/// The path a real reply takes: prompt, parsing, checking against the
/// transcript, storing, reading back and following a name change.
@main
struct SummaryPresentationChecks {
  static var passed = 0
  static func expect(_ value: Bool, _ name: String) { precondition(value, name); passed += 1 }

  static func main() throws {
    let lines: [(String, TimeInterval, String)] = [
      ("話者1", 18, "公開は1月15日の予定でしたが、直す時間が足りなくて、1月22日に延ばしていました。"),
      ("話者2", 760, "22日でも直す時間が3日しかありません。日はいったん決めずに、試した結果を見て決めませんか。"),
      ("話者1", 845, "そうしましょう。2月10日の催しに間に合わなくてもかまいません。"),
      ("話者2", 1338, "試す人は十人の予定でしたが、1月に時間を取れる五人に減らしましょう。"),
      ("話者1", 2650, "予算の案は来週また話しましょう。")
    ]
    let transcript = lines.map { TranscriptSegment(id: UUID(), speaker: $0.0, speakerIsCertain: false, timestamp: $0.1, text: $0.2) }
    var input = MeetingSummaryInput(title: "製品会議", date: .now, duration: 2_880, participantNames: [],
      transcript: transcript, template: .adaptive)
    input.earlierTopics = ["公開の日"]

    // What is asked
    let words = SummaryPrompt.document(for: input, transcript: "")
    expect(!words.contains("presentation"), "頼まない時は、今までと同じ指示だけ")
    input.presentationRequest = .short
    let short = SummaryPrompt.document(for: input, transcript: "")
    input.presentationRequest = .full
    let request = SummaryPrompt.document(for: input, transcript: "原文")
    expect(request.contains("presentation.sceneID") && request.contains("dateMoved: ") && request.contains("前回までの話題と同じ話なら"), "見せ方と場面を頼む")
    let bytes = [words, short, request].map { SummaryPrompt.system.utf8.count + $0.utf8.count }
    expect(bytes[1] - bytes[0] < 9_000 && bytes[2] - bytes[0] < 18_000, "指示の長さ \(bytes)")
    checkPlan(input, bytes: bytes)
    expect(SummarySceneGuide.all.allSatisfy { request.contains($0.id) }, "全部の場面から選べる")
    expect(SummaryViewKind.allCases.allSatisfy { request.contains($0.rawValue + ": ") }, "全部の見せ方から選べる")
    var custom = SummaryTemplateCatalog.market[1]
    custom.isCustom = true
    custom.prompt = "自分の書き方"
    var own = input
    own.template = .market(custom)
    expect(!SummaryPrompt.document(for: own, transcript: "").contains("# ノートの並べ方"), "本人の書き方は変えない")
    print("要約1回の指示（文章だけ・短い・全部）: \(bytes)バイト")

    // The flag raised while recording, and the person's own memo
    var marked = input
    marked.flaggedMoments = MeetingSummaryInput.flaggedMoments(
      [RecordingMarker(timestamp: 850), RecordingMarker(timestamp: 852), RecordingMarker(timestamp: 1_340)], in: transcript)
    expect(marked.flaggedMoments.count == 2 && marked.flaggedMoments[0].contains("そうしましょう"), "旗の直前の発言を、1回ずつ")
    let flagged = SummaryPrompt.document(for: marked, transcript: "")
    expect(flagged.contains("旗を付けた場面") && !flagged.contains("本人のメモ"), "メモは、入れた時だけ渡す")
    marked.ownMemo = "お店の人を2人は入れる"
    expect(SummaryPrompt.document(for: marked, transcript: "").contains("本人のメモ") && !request.contains("旗を付けた場面"), "旗もメモもない時は書かない")

    // What comes back
    let reply = """
    # 製品会議
    先に5人に使ってもらい、直す量を見てから日を決める。

    ## 公開の日
    - 話者2：使ってもらってから、日を決めたい
      - 理由：直す時間が3日しか取れない

    ## 試す人
    - 話者2：1月に空いているのは5人
    <memora-data>
    {"templateID":"content.adaptive","keyPoints":[],"decisions":["公開の日は、試した結果を見て決める","試すのは5人にする"],"openQuestions":["予算"],
     "actions":[{"title":"予算の案を2つ作る","detail":"","owner":"話者1","due":null,"sourceSegmentIDs":["S5"]}],"sourceReferences":[],
     "presentation":{"sceneID":"market.regular","line":"公開の日は、試した結果を見て決める","note":"5人に試してもらってから決める",
      "views":[
       {"kind":"dateMoved","title":"公開の日は、試した結果を見て決める","topic":"公開の日","items":[
         {"value":"1月15日","state":"before","sourceSegmentID":"S1","quote":"公開は1月15日の予定"},
         {"value":"1月22日","state":"before","sourceSegmentID":"S1","quote":"1月22日に延ばして"},
         {"value":"未定","state":"now","sourceSegmentID":"S2","quote":"日はいったん決めずに"}]},
       {"kind":"countChanged","title":"試すのは5人に減らす","topic":"試す人数","items":[
         {"number":10,"unit":"人","state":"before","sourceSegmentID":"S4","quote":"試す人は十人の予定"},
         {"number":5,"unit":"人","state":"now","sourceSegmentID":"S4","quote":"五人に減らし"}]},
       {"kind":"bigNumber","title":"売上は120万円","items":[{"number":120,"unit":"万円","state":"now","sourceSegmentID":"S4","quote":"五人に減らし"}]},
       {"kind":"unknownKind","title":"知らない形","items":[]},
       "壊れた値"],
      "figures":[{"label":"直す時間","value":"3日","sourceSegmentID":"S2","quote":"直す時間が3日しか"},
                 {"label":"催し","value":"2月10日","sourceSegmentID":"S3","quote":"2月10日の催し"},
                 {"label":"作り話","value":"99人","sourceSegmentID":"S3","quote":"2月10日の催し"}]},
     "knowledge":{"schemaVersion":1,"selectedProfileIDs":["content.adaptive"],"contentType":"meeting",
      "topics":[{"id":"t1","title":"公開の日"},{"id":"t2","title":"試す人"}],
      "facts":[
       {"id":"f1","category":"decision","content":"公開の日は、試した結果を見て決める","status":"confirmed","relatedTopicID":"t1","relatedFactIDs":["f2"],"sourceReferences":[{"sourceSegmentID":"S2","quote":"試した結果を見て決めませんか"}]},
       {"id":"f2","category":"rationale","content":"直す時間が3日しか取れない","status":"confirmed","relatedTopicID":"t1","sourceReferences":[{"sourceSegmentID":"S2","quote":"直す時間が3日しかありません"}]},
       {"id":"f3","category":"constraint","content":"2月の催しに間に合わなくてもよい","status":"confirmed","relatedTopicID":"t1","relatedFactIDs":["f1"],"sourceReferences":[{"sourceSegmentID":"S3","quote":"催しに間に合わなくても"}]},
       {"id":"f4","category":"decision","content":"試すのは5人にする","status":"confirmed","relatedTopicID":"t2","sourceReferences":[{"sourceSegmentID":"S4","quote":"五人に減らしましょう。"}]}],
      "coverage":[{"aspect":"予算の上限","status":"notMentioned"}]}}
    </memora-data>
    """
    let index = SummarySourceIndex(transcript)
    guard case .success(let summary) = MeetingSummarizer.parseGeneratedReply(reply, input: input, sourceIndex: index, compact: true) else {
      preconditionFailure("返事を読めない")
    }
    guard let shown = summary.presentation else { preconditionFailure("見せ方がない") }
    expect(shown.views.map(\.kind) == [.dateMoved, .countChanged], "言っていない数の絵と、壊れた絵だけを落とす")
    expect(shown.views[0].items.allSatisfy { item in transcript.contains { $0.id.uuidString == item.sourceSegmentID } }, "短い番号を元の発言に戻す")
    expect(shown.figures.map(\.label) == ["直す時間", "催し"], "言っていない数を出さない")
    expect(shown.line == "公開の日は、試した結果を見て決める" && shown.note == "5人に試してもらってから決める", "表紙の1文")
    expect(shown.sceneID == "market.regular", "場面")

    func parsed(_ change: (String) -> String) -> MeetingSummary? {
      guard case .success(let value) = MeetingSummarizer.parseGeneratedReply(change(reply), input: input, sourceIndex: index, compact: true) else { return nil }
      return value
    }
    let invented = parsed { $0.replacingOccurrences(of: "\"line\":\"公開の日は、試した結果を見て決める\"", with: "\"line\":\"公開は3月9日に決まった\"") }
    expect(invented?.presentation?.line == shown.views[0].title, "表紙に、言っていない日を出さない")
    let without = parsed { $0.replacingOccurrences(of: "\"presentation\":{", with: "\"old\":{") }
    expect(without != nil && without?.presentation == nil && without?.decisions.count == 2, "見せ方がなくても要約は残る")
    let broken = parsed { $0.replacingOccurrences(of: "\"presentation\":{", with: "\"presentation\":7,\"old\":{") }
    expect(broken != nil && broken?.presentation?.isEmpty != false, "見せ方が壊れていても要約は残る")

    // Kept with the version, and read back
    var record = Meeting(id: UUID(), title: "製品会議", createdAt: .now, duration: 2_880, source: .recording, status: .ready,
      summary: summary.markdown, keyPoints: [], decisions: summary.decisions, openQuestions: summary.openQuestions, transcript: transcript)
    var version = TemplateSummary.snapshot(record: record, templateID: summary.templateID, preferences: SummaryPreferences(),
      modelInfo: "確認用", knowledge: summary.knowledge)
    version.presentation = shown
    record.summaryVersions = [version]
    record.activeSummaryVersionID = version.id
    let restored = try JSONDecoder().decode(Meeting.self, from: JSONEncoder().encode(record))
    expect(restored.activeSummaryVersion?.presentation == shown, "保存して読み直しても同じ")
    var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(version)) as! [String: Any]
    object["presentation"] = ["views": [["kind": "future", "title": "x", "items": []], 3], "figures": "?", "line": 4]
    let damaged = try JSONDecoder().decode(TemplateSummary.self, from: JSONSerialization.data(withJSONObject: object))
    expect(damaged.markdown == version.markdown && damaged.presentation?.isEmpty != false, "壊れた見せ方で要約を失わない")
    object.removeValue(forKey: "presentation")
    let old = try JSONDecoder().decode(TemplateSummary.self, from: JSONSerialization.data(withJSONObject: object))
    expect(old.presentation == nil && old.knowledge == version.knowledge, "前の版の記録も読める")

    // Reasons, who said it and where
    let details = SummaryNoteDetails.make(for: record)
    let first = details.entries["公開の日は、試した結果を見て決める"]
    expect(first?.reasons == [.init(label: "理由", text: "直す時間が3日しか取れない"), .init(label: "条件", text: "2月の催しに間に合わなくてもよい")], "理由と条件")
    expect(first?.sources.map(\.time) == [760] && first?.sources.first?.speaker == "話者2", "だれが、何分に")
    expect(details.headings["公開の日"]?.time == 760 && details.topicCount == 2, "話題の始まり")
    expect(details.missing.isEmpty, "定例会議では、聞いていないことを並べない")
    var sales = record
    sales.summaryVersions[0].presentation?.sceneID = "market.sales"
    expect(SummaryNoteDetails.make(for: sales).missing == ["予算の上限"], "商談では、まだ聞いていないことを出す")

    let places = SummaryViewPlacement.make(shown, statements: record.decisions + record.openQuestions, details: details)
    expect(places.cover?.kind == .dateMoved && places.attached["試すのは5人にする"]?.kind == .countChanged && places.opening.isEmpty, "絵の置き場所")

    // A name given later
    let named = transcript.map { segment in
      var segment = segment
      if segment.speaker == "話者2" { segment.speaker = "佐藤"; segment.speakerIsCertain = true }
      return segment
    }
    var renamed = record
    renamed.transcript = named
    SpeakerNameReplacement.follow(before: transcript, in: &renamed)
    expect(renamed.summary.contains("佐藤：使ってもらってから") && renamed.summary.contains("話者1") == record.summary.contains("話者1"), "あとから付けた名前が要約にも入る")
    expect(renamed.currentSummaryKnowledge != nil, "名前を付けても、理由と根拠が残る")
    expect(SpeakerNameReplacement.apply(["話者1": "田中"], to: "話者1と話者10") == "田中と話者10", "話者1と話者10を取りちがえない")
    var edited = record
    edited.transcript = named
    edited.transcript[0].text = "直した文"
    edited.summaryVersions[0].sourceFingerprint = "別の文字起こし"
    SpeakerNameReplacement.follow(before: transcript, in: &edited)
    expect(edited.currentSummaryKnowledge == nil, "本文が変わった記録は、根拠があることにしない")

    checkContinuation()
    checkTrail(shown)
    checkSamples()
    print("SummaryPresentationChecks: \(passed)項目 通過")
  }

  /// Pictures never make a record that fits one request take several.
  static func checkPlan(_ input: MeetingSummaryInput, bytes: [Int]) {
    let unknown = LLMSelection(provider: .openAI, modelID: "opencode:unknown", endpoint: URL(string: "https://bridge.local/v1"),
      credentialAccount: LLMSelection.bridgeCredentialAccount)
    ModelCapabilityRegistry.updateReportedLimits([:])
    let small = MeetingSummarizer.presentationPlan(input, llm: unknown, legend: "", sourceBytes: 40_000)
    expect(small?.input.presentationRequest == SummaryPresentationRequest.none, "上限がわからないモデルには、文章だけを頼む")
    ModelCapabilityRegistry.updateReportedLimits(["\(unknown.provider.rawValue):\(unknown.modelID)":
      ModelReportedLimit(contextTokens: 200_000, maxOutputTokens: 64_000, maxRequestBytes: 96_000, maxConcurrency: 1, source: "check", note: nil)])
    expect(MeetingSummarizer.presentationPlan(input, llm: unknown, legend: "", sourceBytes: 40_000)?.input.presentationRequest == .full, "入る時は全部頼む")
    expect(MeetingSummarizer.presentationPlan(input, llm: unknown, legend: "", sourceBytes: 93_000 - bytes[1])?.input.presentationRequest == .short, "少し足りない時は短くする")
    expect(MeetingSummarizer.presentationPlan(input, llm: unknown, legend: "", sourceBytes: 93_000 - bytes[0])?.input.presentationRequest == SummaryPresentationRequest.none, "絵のために録音を分けない")
    ModelCapabilityRegistry.updateReportedLimits([:])
  }

  static func checkContinuation() {
    let day: TimeInterval = 86_400
    func note(_ days: Double, _ title: String, _ people: Set<String>, _ topics: [String], refused: Set<UUID> = []) -> NoteContinuation.Note {
      .init(id: UUID(), date: Date(timeIntervalSince1970: 2_000_000_000 + days * day), titleKey: title, people: people, topics: topics, refused: refused)
    }
    let old = note(-7, "製品会議", ["田中", "佐藤"], ["公開の日", "試す人数", "予算"])
    let now = note(0, "公開の相談", ["佐藤"], ["公開日", "試す人数"])
    expect(NoteContinuation.answer(for: now, among: [old]) == .link(old.id) || NoteContinuation.answer(for: now, among: [old]) == .ask(old.id), "同じ話題と同じ人")
    expect(NoteContinuation.answer(for: note(0, "公開の相談", ["佐藤"], ["公開の日", "試す人数"]), among: [old]) == .link(old.id), "はっきり同じなら、つなぐ")
    expect(NoteContinuation.answer(for: note(0, "公開の相談", [], ["公開の日", "試す人数"]), among: [old]) == .ask(old.id), "人がわからない時は聞く")
    expect(NoteContinuation.answer(for: note(0, "別の会議", ["佐藤"], ["採用の条件"]), among: [old]) == NoteContinuation.Answer.none, "人が同じだけではつながない")
    expect(NoteContinuation.answer(for: note(0, "別の会議", ["山本"], ["予算"]), among: [old]) == NoteContinuation.Answer.none, "よくある話題だけではつながない")
    expect(NoteContinuation.answer(for: note(0, "定例会議", ["佐藤"], ["進捗", "課題"]), among: [note(-7, "定例会議", ["佐藤"], ["進捗", "課題"])]) == NoteContinuation.Answer.none, "どの会議にもある見出しは数えない")
    expect(NoteContinuation.answer(for: note(0, "公開の相談", ["佐藤"], ["公開の日", "試す人数"], refused: [old.id]), among: [old]) == NoteContinuation.Answer.none, "ちがうと答えたら、もう聞かない")
    expect(NoteContinuation.answer(for: note(80, "製品会議", ["佐藤"], ["公開の日", "試す人数"]), among: [old]) == NoteContinuation.Answer.none, "古すぎる記録はつながない")
    expect(NoteContinuation.answer(for: old, among: [now]) == NoteContinuation.Answer.none, "あとの記録にはつながない")
  }

  /// The examples used for screenshots obey the same rules as a real summary.
  static func checkSamples() {
    expect(Set(SummaryViewSamples.all.map(\.kind)) == Set(SummaryViewKind.allCases), "見本が35の形を全部持つ")
    for view in SummaryViewSamples.all {
      do { try SummaryViewValidator.check(view, sources: SummaryViewSamples.sources(for: view)) } catch { preconditionFailure("\(view.kind) \(error)") }
      expect(!SummaryViewText.lines(view).isEmpty && !SummaryViewText.spoken(view).contains("nil"), "読み上げ \(view.kind)")
    }
    for note in SummaryViewSamples.notes(now: .now) {
      let presentation = note.activeSummaryVersion?.presentation
      let checked = presentation?.validated(transcript: note.transcript) { UUID(uuidString: $0) }
      expect(checked?.views == presentation?.views && checked?.figures == presentation?.figures && checked?.line == presentation?.line, "ノートの見本 \(note.id)")
    }
    let latest = SummaryViewSamples.notes(now: .now)[0]
    let details = SummaryNoteDetails.make(for: latest)
    expect(details.entries.count == 4 && details.entries[latest.decisions[2]]?.reasons.map(\.label) == ["理由", "代わりに"], "見本の理由")
    let projection = SummaryBodyProjection.make(markdown: latest.summary, meeting: latest, tasks: [])
    let parts = projection.displayParts
    expect(parts.lead.hasPrefix("1月22日の公開は") && parts.rest.hasPrefix("## 公開の日"), "全体と話題に分ける")
    expect(projection.merging(editedLead: parts.lead) == latest.summary && projection.merging(editedRest: parts.rest) == latest.summary, "直さなければ同じ文")
    let changed = projection.merging(editedLead: "短い文。")
    expect(changed.hasPrefix("短い文。\n\n## 公開の日") && changed.hasSuffix("くらべたい"), "上だけ直しても、下は残る")
    expect(!SummaryBodyProjection.hasWords("# 製品会議\n") && SummaryBodyProjection.hasWords("# 製品会議\n先に試す"), "題名だけの時は出さない")
    expect(SummaryDateParts("1月15日") == SummaryDateParts("1/15") && SummaryDateParts("1月15日(金)").month == "1月" && SummaryDateParts("未定").month == nil, "日付の読み方")
    let weeks = SummaryMonthGrid.make(year: 2027, month: 1)
    expect(weeks.count == 6 && weeks[0].compactMap { $0 } == [1, 2] && weeks[5].compactMap { $0 } == [31], "1月のカレンダー")
  }

  static func checkTrail(_ shown: SummaryPresentation) {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    var earlier = shown.views[0]
    earlier.title = "公開は1月22日に延ばす"
    let first = UUID(), second = UUID(), third = UUID()
    let trails = NoteTopicTrail.make([(first, now, shown.views), (second, now.addingTimeInterval(-604_800), [earlier]),
      (third, now.addingTimeInterval(-1_209_600), [earlier])])
    expect(trails.map(\.topic) == ["公開の日", "試す人数"], "話題ごとにまとめる")
    expect(trails[0].steps.map(\.meetingID) == [first, second], "変わらなかった回は出さない")
  }
}
