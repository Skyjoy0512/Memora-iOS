import Foundation

/// What the model is told about scenes, the cover and the pictures. Kept apart
/// from `SummaryPrompt`, which decides how the text itself is written.
enum SummaryPresentationPrompt {
  /// Scenes whose missing questions are worth showing. Elsewhere, listing what
  /// nobody mentioned would only sound like a complaint.
  static let scenesWithMissingQuestions: Set<String> = [
    "market.sales", "market.hearing", "market.handover", "market.interview", "work.inspection",
    "work.consultation", "work.customer-handover", "work.shift-handover"
  ]

  /// The scene and the order of the note. A person's own format is followed as
  /// written, so it gets no writing rules.
  static func format(for input: MeetingSummaryInput) -> String {
    guard input.presentationRequest != .none else { return "" }
    let scenes = scenes(for: input)
    return input.template.preservesFormat ? scenes : scenes + "\n" + writing
  }

  /// Full guidance for the scenes this record most likely is, the names of the
  /// rest. The model reads the text and picks.
  private static func scenes(for input: MeetingSummaryInput) -> String {
    let likely = likelyScenes(input)
    let chosen = Set(likely.map(\.id))
    let rest = input.presentationRequest == .full ? SummarySceneGuide.all.filter { !chosen.contains($0.id) } : []
    return """
    # 場面
    本文を読んで、いちばん合う場面を1つ選び、IDをpresentation.sceneIDに書く。合うものがなければnull。順番は手がかりにすぎない。
    \(likely.map(\.instruction).joined(separator: "\n"))
    \(rest.isEmpty ? "" : "ほかの場面: " + rest.map(\.indexLine).joined(separator: " / "))
    """
  }

  static func likelyScenes(_ input: MeetingSummaryInput) -> [SummarySceneGuide] {
    let text = input.transcript.map(\.text).joined(separator: "\n")
    var seen = Set<String>()
    let ids = SummarySceneClassifier.ranked(text).map(\.id) + [input.template.id]
      + input.automaticCandidates.map(\.id) + ["market.regular", "work.journal", "work.learning"]
    return ids.filter { seen.insert($0).inserted }.compactMap(SummarySceneGuide.guide)
      .prefix(input.presentationRequest == .full ? 5 : 2).map { $0 }
  }

  /// Every picture when there is room, otherwise the ones any record can hold
  /// and the ones that suit the likely scenes.
  static func kinds(for input: MeetingSummaryInput) -> [SummaryViewKind] {
    guard input.presentationRequest != .full else { return SummaryViewKind.allCases }
    let wanted = Set(SummaryViewKind.universal + likelyScenes(input).flatMap(\.views))
    return SummaryViewKind.allCases.filter(wanted.contains)
  }

  /// How the note reads once the cover has already said the main thing.
  private static let writing = """
  # ノートの並べ方
  表紙にはpresentation.lineの1文が出る。本文ではその文をくり返さず、続きから書く。
  - 見出しの前に、全体がわかる文章を2〜4文。何がどう変わり、次に何が起きるか。見出しは付けない。
  - 話したことは話題ごとに ## 見出しを付ける。だれの発言かが大事な時は「- 田中：使ってもらってから日を決めたい」のように、話者のラベルを頭に置く。理由と条件は、行頭に半角の空白を2つ入れた子の箇条書きにする。
  - 決まったこと、することになった行動、まだ決まっていないことは、アプリが抽出データから別に並べる。本文に同じ一覧を作らない。話題の中で結論に触れるのはよい。
  - 見出しは普通の言葉にする（「懸念点・反論」ではなく「聞かれたこと」）。「重要」「まとめると」などの前置きを付けない。
  - 長い記録は話題を落とさない。短い記録はふくらませない。
  """

  static func contract(for input: MeetingSummaryInput) -> String {
    guard input.presentationRequest != .none else { return "" }
    let topics = input.earlierTopics.prefix(24).joined(separator: "、")
    return """
    memora-dataのJSONに、もう1つpresentationを足す。これは表紙と絵のための情報で、本文の代わりではない。本文にも必要なことは文章で書く。
    "presentation":{"sceneID":null,"line":"表紙の1文","note":"その理由や次の一手を1行","views":[],"figures":[]}
    lineは、この記録をあとで開いた人に最初に伝えること1つ。いちばん大きい変化か結論を、起きたことのまま\(SummaryPresentation.lineLimit - 8)字以内で書く。「〜について話した」「〜を議論」は書かない。見出しのような体言止めにしない。noteはlineと同じことを言わず\(SummaryPresentation.noteLimit - 8)字以内。なければnull。
    lineとnoteに書く数字と日付は、話に出たものだけ。
    viewsは、文章より絵のほうが早くわかる時だけ、大事な順に0〜\(SummaryView.maximumViews)個。1つ目は表紙に出る。合う形がなければ空にする。同じkindは1つまで。
    {"kind":"dateMoved","title":"公開の日は、試した結果を見て決める","topic":"公開の日","items":[{"value":"1月15日","state":"before","sourceSegmentID":"入力のID","quote":"逐語引用"},{"value":"未定","state":"now","sourceSegmentID":"入力のID","quote":"逐語引用"}]}
    itemsの項目は label, value, group, number, start, end, unit, note, state, sourceSegmentID, quote。使わない項目は書かない。stateは before, now, rejected, open, done, notSeen, alert。
    全部のitemに、その内容を言った発言のIDと逐語引用を付ける。引用がない物、だれも言っていない数字、計算した数字は入れない。言っていない所を「よし」にしない。見ていない所はnotSeen、していないことはopen。
    titleは\(SummaryView.titleLimit)字、labelとgroupは\(SummaryView.labelLimit)字、valueとnoteは\(SummaryView.valueLimit)字以内。長くなるなら絵にしない。人の性格、能力、気持ち、点数、順位を絵にしない。
    topicは何の話かを短い名詞で書く。\(topics.isEmpty ? "" : "前回までの話題と同じ話なら、同じ言葉を使う: \(topics)。")
    kindと入れ方:
    \(kinds(for: input).map(\.instruction).joined(separator: "\n"))
    figuresは、あとで見返しそうな数と日を最大\(SummaryPresentation.maximumFigures)個。{"label":"直す時間","value":"3日","sourceSegmentID":"入力のID","quote":"逐語引用"}。何の数かがlabelだけでわかるようにする。大事な数がなければ空。
    """
  }

  /// Long recordings are read in parts. The pictures need these to survive.
  static func partFocus(for input: MeetingSummaryInput) -> String {
    input.presentationRequest == .none ? "" : "前の値と今の値、比べた条件、時刻、量、人数、順番、だれが賛成・反対したかは、segmentIDと逐語引用を付けて残す。"
  }
}
