import Foundation

/// Decides where one promised action goes. The task list only takes what the
/// person took on in their own voice; everything unclear stays in the record
/// until they say so, because a list full of other people's work is not read.
enum TaskIntake {
  struct Turn: Equatable, Sendable {
    var id: String
    var speakerID: String?
    var text: String
    /// Set only when the person named this voice and it is not their own.
    var otherName: String?
  }

  struct Me: Equatable, Sendable {
    /// "鈴木太郎", a nickname, the account name.
    var names: [String]
    /// The voice in this record that matched the registered one. Nil when no
    /// voice is registered or nothing matched clearly.
    var speakerID: String?
    /// Others in the record. A shared family name needs asking.
    var otherNames: [String] = []
  }

  struct Action: Equatable, Sendable {
    var title: String
    var owner: String?
    var due: Date?
    /// The lines the summary took this from, oldest first.
    var evidence: [String]
  }

  struct Open: Equatable, Sendable {
    var id: UUID
    var title: String
    var due: Date?
    var seriesID: String?
  }

  enum Reason: String, Sendable {
    case tookItOn, acceptedRequest, ownMemo
    case voiceUnknown, sameName, noAnswer, notAPromise
    case someoneElse, nobodyNamed, noEvidence

    /// Why it is asked about, in the words shown under the quote.
    var question: String? {
      switch self {
      case .voiceUnknown: "だれの声か、まだ分からない"
      case .sameName: "同じ名字の人がいる"
      case .noAnswer: "返事が聞こえなかった"
      case .notAPromise: "引き受けたか、はっきりしない"
      case .noEvidence: "元の発言が見つからない"
      default: nil
      }
    }
  }

  enum Place: Equatable, Sendable {
    case mine(Reason)
    case ask(Reason)
    case recordOnly(Reason)
  }

  struct Decision: Equatable, Sendable {
    var place: Place
    /// The line that settled it, or the one to listen to before answering.
    var turnID: String?
    /// "私" said by someone whose voice has a name.
    var speakerName: String?
  }

  static func place(_ action: Action, me: Me, turns: [Turn]) -> Place {
    decide(action, me: me, turns: turns).place
  }

  static func decide(_ action: Action, me: Me, turns: [Turn]) -> Decision {
    let index = Dictionary(turns.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
    let lines = action.evidence.compactMap { index[$0] }.sorted()
    let named = action.owner.map { match($0, me: me) } ?? .none
    func decided(_ place: Place, _ line: Int?, speaker: String? = nil) -> Decision {
      Decision(place: place, turnID: line.map { turns[$0].id }, speakerName: speaker)
    }
    guard let first = lines.first else {
      // Credited to the person, but the line is not found: ask rather than
      // lose their own work, or file work that may not be theirs.
      return decided([.me, .shared].contains(named) ? .ask(.noEvidence) : .recordOnly(.noEvidence), nil)
    }
    if named == .other { return decided(.recordOnly(.someoneElse), first) }
    if named == .shared { return decided(.ask(.sameName), first) }

    // Said by the person: "予算は私のほうで2案作ります".
    if let voice = me.speakerID, let line = lines.first(where: { turns[$0].speakerID == voice && isPromise(turns[$0].text) }) {
      return decided(.mine(.tookItOn), line)
    }
    // Asked by name, and answered: "鈴木さん、お願いします" "はい". The name
    // often comes a line after the work itself.
    let asked = named == .me ? lines.flatMap { [$0, $0 + 1, $0 + 2] }.filter(turns.indices.contains) : lines
    if let request = asked.first(where: { !isMine(turns[$0], me) && calls(me, in: turns[$0].text) }) {
      if sharesFamilyName(me), !callsFullName(me, in: turns[request].text) { return decided(.ask(.sameName), request) }
      guard let voice = me.speakerID else { return decided(.ask(.voiceUnknown), request) }
      guard let answer = turns[(request + 1)...].prefix(3).first(where: { $0.speakerID == voice }) else {
        return decided(.ask(.noAnswer), request)
      }
      if isRefusal(answer.text) { return decided(.recordOnly(.someoneElse), request) }
      return decided(isAcceptance(answer.text) ? .mine(.acceptedRequest) : .ask(.noAnswer), request)
    }
    switch named {
    case .me: return decided(me.speakerID == nil ? .ask(.voiceUnknown) : .ask(.notAPromise), first)
    case .selfWord:
      // "私" is whoever said it. Without a voice or a name nobody knows who.
      let line = lines.first { isPromise(turns[$0].text) } ?? first
      if let name = turns[line].otherName { return decided(.recordOnly(.someoneElse), line, speaker: name) }
      guard me.speakerID != nil else { return decided(.ask(.voiceUnknown), line) }
      return decided(isMine(turns[line], me) ? .ask(.notAPromise) : .recordOnly(.someoneElse), line)
    default:
      let line = lines.first { isPromise(turns[$0].text) } ?? first
      return decided(.recordOnly(.nobodyNamed), line, speaker: isPromise(turns[line].text) ? turns[line].otherName : nil)
    }
  }

  private static func isMine(_ turn: Turn, _ me: Me) -> Bool {
    guard let voice = me.speakerID else { return false }
    return turn.speakerID == voice
  }

  /// The same homework comes up again next week. It is one task, not two.
  static func existing(for action: Action, seriesID: String?, open: [Open]) -> Open? {
    guard let seriesID else { return nil }
    let title = plain(action.title)
    return open.filter { $0.seriesID == seriesID }
      .map { ($0, ActionSpeakerMatch.similarity(title, plain($0.title))) }
      .filter { $0.1 >= 0.62 }.max { $0.1 < $1.1 }?.0
  }

  // MARK: - Names

  enum Named: Equatable { case none, me, selfWord, shared, other }

  static func match(_ owner: String, me: Me) -> Named {
    let owner = bare(owner)
    guard !owner.isEmpty else { return .none }
    if ["私", "自分", "わたし", "僕", "俺", "ぼく", "me"].contains(owner.lowercased()) { return .selfWord }
    let mine = me.names.map(bare).filter { !$0.isEmpty }
    if mine.contains(owner) { return .me }
    // "鈴木" for 鈴木太郎. One character is too little to tell people apart.
    if owner.count >= 2, mine.contains(where: { $0.hasPrefix(owner) || $0.hasSuffix(owner) }) {
      return me.otherNames.map(bare).contains { $0.hasPrefix(owner) || $0.hasSuffix(owner) } ? .shared : .me
    }
    return .other
  }

  static func bare(_ name: String) -> String {
    var name = name.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace && !"@・、。".contains($0) }
    var changed = true
    while changed {
      changed = false
      for suffix in ["さん", "さま", "様", "くん", "君", "ちゃん", "氏", "部長", "課長", "係長", "社長", "店長", "主任", "先生", "リーダー"]
      where name.hasSuffix(suffix) && name.count > suffix.count {
        name.removeLast(suffix.count)
        changed = true
      }
    }
    return name
  }

  /// The ways one is called: the full name, or the first two or three
  /// characters followed by さん and the like.
  private static func calls(_ me: Me, in text: String) -> Bool {
    if callsFullName(me, in: text) { return true }
    return me.names.map(bare).contains { name in
      (2...3).contains { length in
        guard name.count >= length else { return false }
        let short = String(name.prefix(length))
        return ["さん", "くん", "君", "様", "ちゃん", "、"].contains { text.contains(short + $0) }
      }
    }
  }

  private static func callsFullName(_ me: Me, in text: String) -> Bool {
    me.names.map(bare).contains { $0.count >= 3 && text.contains($0) }
  }

  private static func sharesFamilyName(_ me: Me) -> Bool {
    me.names.map(bare).contains { name in
      name.count >= 3 && me.otherNames.map(bare).contains { $0 != name && $0.prefix(2) == name.prefix(2) }
    }
  }

  // MARK: - Words

  static func isPromise(_ text: String) -> Bool {
    let text = plain(text)
    if ["ましょうか", "ますか", "ませんか", "しょうか", "たいですね", "といいですね", "べき", "ほうがいい", "かもしれ", "ません", "ましたら"].contains(where: text.contains) { return false }
    if ["してください", "お願いします", "してもらえ"].contains(where: text.contains) { return false }
    return ["ます", "おきます", "やるよ", "やっとく", "しとく", "やっておく", "しておく", "引き受け", "担当します", "私がやる", "僕がやる", "まかせて", "任せて"].contains(where: text.contains)
      && !["ています", "ております", "思います", "あります", "おります", "できます", "なります", "ございます"].contains(where: { text.hasSuffix($0) })
  }

  static func isAcceptance(_ text: String) -> Bool {
    let text = plain(text)
    return !isRefusal(text) && ["はい", "わかりました", "分かりました", "了解", "承知", "やります", "やっておきます", "いいですよ", "大丈夫です", "まかせて", "任せて", "オッケー", "ok"].contains { text.lowercased().contains($0) }
  }

  static func isRefusal(_ text: String) -> Bool {
    let text = plain(text)
    return ["むずかしい", "難しい", "できない", "できません", "無理", "すみませんが", "ちょっと今", "ほかの人", "他の人", "代わりに"].contains(where: text.contains)
  }

  private static func plain(_ text: String) -> String {
    text.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace && !"、。,.「」！!".contains($0) }
  }
}
