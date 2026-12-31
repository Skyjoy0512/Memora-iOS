#if DEBUG
import Foundation

/// Notes where the same person says similar things on different days, so the
/// page of a person can be photographed without a recording.
extension SummaryViewSamples {
  static let personID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000C002")!

  static func personNotes(now: Date) -> [Meeting] {
    let day: TimeInterval = 86_400
    func note(_ number: Int, days: Double, title: String, line: String, topics: [String], open: [String],
              quotes: [(topic: Int, time: TimeInterval, text: String)]) -> Meeting {
      let segments = quotes.enumerated().map { index, quote in
        TranscriptSegment(id: UUID(uuidString: "A8E50000-0000-4000-8000-0000000B\(number)\(index)00")!, speaker: "佐藤",
                          speakerIsCertain: true, timestamp: quote.time, text: quote.text)
      }
      var note = Meeting(id: UUID(uuidString: "A8E50000-0000-4000-8000-00000000F01\(number)")!, title: title,
        createdAt: now.addingTimeInterval(-days * day), duration: 2_400, source: .recording, status: .ready,
        summary: "\(line)。", keyPoints: [], decisions: [], openQuestions: open, transcript: segments, spaceID: nil, audioURL: nil)
      note.spaceID = spaceID
      note.participantIDs = samplePeople.map(\.id)
      let knowledge = SummaryKnowledge(contentType: .meeting,
        topics: topics.enumerated().map { .init(id: "t\($0.offset)", title: $0.element) },
        facts: quotes.enumerated().map { index, quote in
          .init(id: "f\(index)", category: .rationale, content: quote.text, status: .confirmed, relatedTopicID: "t\(quote.topic)",
                sourceReferences: [.init(sourceSegmentID: segments[index].id.uuidString, quote: quote.text)])
        })
      return stored(note, knowledge: knowledge, presentation: SummaryPresentation(line: line))
    }
    return [
      note(1, days: 4, title: "店舗の打ち合わせ", line: "お店の人に先に見せる", topics: ["直す時間", "お店の人の声"], open: ["見せる店の数"],
           quotes: [(0, 495, "15日だと、直す時間が足りないです。"), (1, 1_300, "お店の人が使えないと意味がないので、先に見せたいです。")]),
      note(2, days: 11, title: "顔合わせ", line: "製品の担当が佐藤さんになった", topics: ["直す時間", "予算"], open: ["予算"],
           quotes: [(0, 1_992, "先に直す日を決めませんか。")]),
      note(3, days: 18, title: "店を回った日", line: "3つの店で使いにくい所を聞いた", topics: ["直す時間", "お店の人の声"], open: [],
           quotes: [(0, 750, "急ぐと、あとで2倍かかるので。"), (1, 900, "レジの横に置けるかを、皆さん気にしていました。")])
    ]
  }

  static let longShareID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000F010")!

  /// A note with more rows than one A4 page can hold, so the long PDF path is
  /// rendered by the same example view as the one-page note.
  static func longShareNote(now: Date) -> Meeting {
    let decisions = (1...14).map { "\($0)番目の決めごとを、次の会議までに確かめる" }
    let questions = (1...8).map { "\($0)番目のまだ決まっていないこと" }
    let sections = (1...8).map { index in
      "## 話したこと\(index)\n" + (1...4).map { "- 発言\(index)-\($0)：もう少し詳しく確かめる必要がある" }.joined(separator: "\n")
    }.joined(separator: "\n\n")
    var note = Meeting(id: longShareID, title: "長いノート", createdAt: now, duration: 3_600,
      source: .recording, status: .ready,
      summary: "長いノートの概要です。決めたことと残っていることを、読みやすい順にまとめました。\n\n" + sections,
      keyPoints: [], decisions: decisions, openQuestions: questions, transcript: [], spaceID: nil, audioURL: nil)
    note.spaceID = spaceID
    note.participantIDs = samplePeople.map(\.id)
    return stored(note, knowledge: nil,
      presentation: SummaryPresentation(line: "長いノートでも、内容を削らずに読める形で残す", views: []))
  }
}

#endif
