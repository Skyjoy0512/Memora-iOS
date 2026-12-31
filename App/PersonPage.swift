import Foundation

/// What the page of one person says beyond the list of notes. Everything is
/// counted from saved notes. No character, ability or feeling is guessed, and
/// what concerns someone's health, home or beliefs never appears.
struct PersonPage: Equatable, Sendable {
  struct Quote: Hashable, Identifiable, Sendable {
    /// The line in the transcript.
    var id: UUID
    var meetingID: UUID
    var meetingTitle: String
    var date: Date
    var time: TimeInterval
    var text: String
    var topic: String
  }

  struct Record: Sendable {
    var id: UUID
    var title: String
    var date: Date
    /// Subjects of the note, in its own words.
    var topics: [String]
    /// Words this person is known to have said, each under one subject.
    var quotes: [Quote]
    /// Homework they took on in this note.
    var tasks: [String]
    /// The one sentence of the note, if its summary has one.
    var line: String?
    var decisions: [String] = []
    var openQuestions: [String] = []
  }

  /// A question left open in notes with this person. The same question in
  /// several notes is one line with a count.
  struct Question: Hashable, Identifiable, Sendable {
    var text: String
    /// Newest first.
    var meetingIDs: [UUID]
    var id: String { NoteContinuation.key(text) }
  }

  struct Topic: Hashable, Identifiable, Sendable {
    /// Stays the same when the name shown is changed.
    var key: String
    var name: String
    var meetingIDs: [UUID]
    var quotes: [Quote]
    var id: String { key }
  }

  struct Overview: Equatable, Sendable {
    var text: String
    /// Notes the sentences come from, newest first.
    var sourceIDs: [UUID]
  }

  var topics: [Topic]
  var questions: [Question] = []
  var overview: Overview?

  /// A subject has to come back before it is shown as something they talk about.
  static let minimumMeetings = 2
  /// Three times, and in more than one conversation.
  static let minimumQuotes = 3
  static let tiles = 3
  static let maximumQuestions = 8

  var often: [Topic] {
    Array(topics.filter { $0.meetingIDs.count >= Self.minimumMeetings }.prefix(Self.tiles))
  }

  /// Subjects this person raised themselves, again and again.
  var valued: [Topic] {
    topics.filter { $0.quotes.count >= Self.minimumQuotes && Set($0.quotes.map(\.meetingID)).count >= Self.minimumMeetings }
      .sorted { $0.quotes.count > $1.quotes.count }
  }

  static func make(records: [Record], hidden: [String] = [], names: [String: String] = [:]) -> PersonPage {
    let records = records.sorted { $0.date > $1.date }
    var topics: [Topic] = []
    func index(of title: String) -> Int? { topics.firstIndex { NoteContinuation.isSame($0.name, title) } }
    for record in records {
      for title in record.topics where isShareable(title) && NoteContinuation.isSubject(title) {
        if let index = index(of: title) {
          if !topics[index].meetingIDs.contains(record.id) { topics[index].meetingIDs.append(record.id) }
        } else {
          topics.append(Topic(key: NoteContinuation.key(title), name: title, meetingIDs: [record.id], quotes: []))
        }
      }
      for quote in record.quotes where isShareable(quote.text) {
        guard let index = index(of: quote.topic),
              !topics[index].quotes.contains(where: { $0.id == quote.id }) else { continue }
        topics[index].quotes.append(quote)
      }
    }
    // A newer note may word the subject a little differently. What was taken
    // off the page or renamed is still the same subject.
    let shown = topics.filter { topic in !hidden.contains { NoteContinuation.isSame($0, topic.name) } }.map { topic -> Topic in
      var topic = topic
      let name = names[topic.key] ?? names.first { NoteContinuation.isSame($0.key, topic.name) }?.value
      if let name, !name.isEmpty { topic.name = name }
      return topic
    }
    // Swift's sort does not keep equal items in order, so recency is part of it.
    let ordered = shown.enumerated().sorted {
      $0.element.meetingIDs.count == $1.element.meetingIDs.count
        ? $0.offset < $1.offset : $0.element.meetingIDs.count > $1.element.meetingIDs.count
    }.map(\.element)
    var page = PersonPage(topics: ordered, overview: nil)
    page.questions = questions(records)
    page.overview = overview(records: records, often: page.often)
    return page
  }

  /// Old questions are often settled without a word, so only recent notes count,
  /// and a later decision about the same thing closes the question.
  private static func questions(_ records: [Record]) -> [Question] {
    var result: [Question] = []
    var settled: [String] = []
    guard let newest = records.first?.date else { return [] }
    for record in records where newest.timeIntervalSince(record.date) <= NoteContinuation.window {
      for text in record.openQuestions where isShareable(text) && !NoteContinuation.key(text).isEmpty {
        if let index = result.firstIndex(where: { NoteContinuation.isSame($0.text, text) }) {
          if !result[index].meetingIDs.contains(record.id) { result[index].meetingIDs.append(record.id) }
        } else if !settled.contains(where: { NoteContinuation.isSame($0, text) }) {
          result.append(Question(text: text, meetingIDs: [record.id]))
        }
      }
      settled += record.decisions
    }
    return Array(result.prefix(maximumQuestions))
  }

  /// Two or three plain sentences put together from the notes, without a model.
  private static func overview(records: [Record], often: [Topic]) -> Overview? {
    var sentences: [String] = []
    var sources: [UUID] = []
    if !often.isEmpty {
      sentences.append("\(often.prefix(2).map { "「\($0.name)」" }.joined())の話をよくしています。")
      sources += often.prefix(2).flatMap { $0.meetingIDs.prefix(2) }
    }
    for record in records.prefix(6) where sentences.count < 3 {
      let day = MinutesDateFormat.shortDate(record.date)
      if let task = record.tasks.first {
        let more = record.tasks.count > 1 ? "など\(record.tasks.count)つ" : ""
        sentences.append("\(day)に「\(task)」\(more)を引き受けました。")
      } else if let line = record.line?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty, isShareable(line) {
        sentences.append("\(day)は「\(line)」という話でした。")
      } else { continue }
      sources.append(record.id)
    }
    guard !sentences.isEmpty else { return nil }
    let wanted = Set(sources)
    return Overview(text: sentences.joined(), sourceIDs: records.map(\.id).filter(wanted.contains))
  }

  /// "佐藤さん", without a second さん.
  static func called(_ name: String) -> String {
    ["さん", "様", "くん", "ちゃん", "先生", "部長", "課長", "社長", "自分", "）", ")"].contains(where: name.hasSuffix) ? name : name + "さん"
  }

  private static let privateWords = [
    "病気", "病院", "体調", "入院", "手術", "通院", "診断", "薬", "うつ", "メンタル", "妊娠", "出産", "障害",
    "宗教", "信仰", "政治", "選挙", "支持政党", "離婚", "結婚", "恋人", "妻", "夫", "子ども", "息子", "娘", "家族", "介護",
    "年収", "給料", "給与", "借金", "国籍", "性格", "機嫌"
  ]

  /// A note may mention these, and the note keeps them. They are never put
  /// together into a picture of a person.
  static func isShareable(_ text: String) -> Bool {
    !privateWords.contains(where: text.contains)
  }
}
