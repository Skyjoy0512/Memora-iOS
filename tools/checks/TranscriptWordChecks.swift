import Foundation

@main
struct TranscriptWordChecks {
  static func main() throws {
    try ChunkOverlapChecks.run()
    let id = UUID()
    func change(_ a: String, _ b: String) -> String? {
      TranscriptWordChange.between(a, b, segmentID: id).map { "\($0.heard)>\($0.correct)" }
    }
    precondition(change("目盛りの画面を見せます", "Memoraの画面を見せます") == "目盛り>Memora", "\(change("目盛りの画面を見せます", "Memoraの画面を見せます") ?? "-")")
    precondition(change("左藤さんに聞く", "佐藤さんに聞く") == "左藤>佐藤", change("左藤さんに聞く", "佐藤さんに聞く") ?? "-")
    precondition(change("オープンコートで作る", "OpenCodeで作る") == "オープンコート>OpenCode")
    precondition(change("オープンコートで作る", "オープンコードで作る") == "オープンコート>オープンコード")
    precondition(change("今日は、公開の日を決めます。", "公開の日は来週にします。") == nil)
    precondition(change("予算", "予算の話") == nil && change("同じ", "同じ") == nil)

    let pairs = [TranscriptCorrections.Pair(heard: "目盛り", correct: "Memora")]
    func fix(_ text: String, _ glossary: [String] = []) -> String { TranscriptCorrections.apply(text, pairs: pairs, glossary: glossary) }
    precondition(fix("目盛りで録音、目盛りを開く") == "Memoraで録音、Memoraを開く")
    precondition(TranscriptCorrections.apply("左藤さんと左藤川", pairs: [.init(heard: "左藤", correct: "佐藤")], glossary: []) == "佐藤さんと左藤川")
    precondition(fix("メモラの画面", ["Memora"]) == "Memoraの画面", fix("メモラの画面", ["Memora"]))
    precondition(fix("ＭＥＭＯＲＡの画面", ["Memora"]) == "Memoraの画面")
    precondition(fix("メモの画面", ["Memora"]) == "メモの画面" && fix("後悔した", ["公開"]) == "後悔した")

    let suite = "memora.transcript.words.checks"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    TranscriptCorrections.remember(.init(heard: "目盛り", correct: "めもら"), in: defaults)
    TranscriptCorrections.remember(.init(heard: "目盛り", correct: "Memora"), in: defaults)
    precondition(TranscriptCorrections.stored(defaults) == pairs)
    TranscriptCorrections.forget(heard: "目盛り", in: defaults)
    precondition(TranscriptCorrections.stored(defaults).isEmpty)

    let folder = UUID(), other = UUID()
    SummaryFolderTemplate.set("a", for: folder, in: defaults)
    SummaryFolderTemplate.set("b", for: other, in: defaults)
    precondition(SummaryFolderTemplate.templateID(for: folder, in: defaults) == "a" && SummaryFolderTemplate.folderID(for: "b", in: defaults) == other)
    SummaryFolderTemplate.set("a", for: other, in: defaults)
    precondition(SummaryFolderTemplate.templateID(for: folder, in: defaults) == nil && SummaryFolderTemplate.folderID(for: "b", in: defaults) == nil)
    SummaryFolderTemplate.set("a", for: nil, in: defaults)
    precondition(SummaryFolderTemplate.templateID(for: other, in: defaults) == nil && SummaryFolderTemplate.templateID(for: nil, in: defaults) == nil)

    let transcript = [("佐藤", "試す5人は、5人とも決まりました。"), ("自分", "予算の案は、1つはできています。"), ("田中", "天気がいいですね。")]
      .enumerated().map { TranscriptSegment(id: UUID(), speaker: $0.element.0, speakerIsCertain: true, timestamp: Double($0.offset) * 60, text: $0.element.1) }
    let first = UUID(), second = UUID(), third = UUID()
    let asked = TaskFollowUp.find(tasks: [(first, "試す5人を選ぶ"), (second, "予算の案を2つ作る"), (third, "案内の文を書く")],
                                  in: transcript, answered: [])
    precondition(asked.map(\.taskID) == [first, second], "\(asked.map(\.title))")
    precondition(asked[0].soundsDone && !asked[1].soundsDone && asked[0].speaker == "佐藤")
    precondition(TaskFollowUp.find(tasks: [(first, "試す5人を選ぶ")], in: transcript, answered: [first]).isEmpty)

    func asks(_ heard: String, _ correct: String) -> Bool {
      TranscriptWordChange(heard: heard, correct: correct, segmentID: transcript[0].id).isWorthAsking(in: transcript)
    }
    precondition(asks("目盛り", "Memora") && asks("予算", "予定") && !asks("でした", "です") && !asks("30", "20"))

    var search = TranscriptSearch(query: "ＡＩ")
    search.update(in: transcript); precondition(search.matches.isEmpty && search.label == "なし")
    search.query = "5人"; search.update(in: transcript); precondition(search.label == "1 / 1")
    search.query = "い"; search.update(in: transcript); let count = search.matches.count
    precondition(count >= 2); search.step(-1); precondition(search.position == count - 1); search.step(1); precondition(search.position == 0)
    precondition(TranscriptWordChange.segments(in: transcript, containing: "予算", except: transcript[0].id).count == 1)
    print("TranscriptWordChecks: passed (one corrected word, whole words, glossary spelling, follow-up questions, search)")
  }
}

/// A line spoken across a cut is kept once and whole.
enum ChunkOverlapChecks {
  static func run() throws {
    let total = 700.0
    let chunks = try SourceMediaChunk.plan(duration: total)
    precondition(chunks.map(\.duration) == [300, 300, 100])
    let first = chunks[0].padded(within: total), second = chunks[1].padded(within: total), last = chunks[2].padded(within: total)
    precondition(first.start == 0 && first.duration == 304 && second.start == 296 && second.duration == 308 && last.duration == 104)
    func line(_ from: Double, _ to: Double, in chunk: SourceMediaChunk) -> TranscriptSegment {
      TranscriptSegment(id: UUID(), speaker: "話者", speakerIsCertain: false, timestamp: from - chunk.start, text: "公開の日", endTime: to - chunk.start)
    }
    for (from, to) in [(297.0, 301.0), (299.0, 303.0), (298.0, 302.0), (290.0, 299.5), (300.5, 302.0)] {
      let a = try chunks[0].owned([line(from, to, in: first)].filter { $0.endTime! <= first.duration }, from: first, total: total)
      let b = try chunks[1].owned([line(from, to, in: second)].filter { $0.timestamp >= 0 }, from: second, total: total)
      precondition(a.count + b.count == 1, "\(from)-\(to): \(a.count)+\(b.count)")
      for kept in a { precondition(kept.timestamp >= 0 && kept.endTime! <= 300) }
      for kept in b { precondition(kept.timestamp >= 0 && kept.endTime! <= 300) }
    }
    let end = try chunks[2].owned([line(699.5, 700.4, in: last)], from: last, total: total)
    precondition(end.count == 1 && end[0].endTime == 100)
    do { _ = try chunks[0].owned([line(400, 401, in: first)], from: first, total: total); preconditionFailure("Impossible time accepted") }
    catch SourceMediaFailure.invalidTranscript { }
    let progress = TranscriptionProgress(heard: 1_800, total: 2_860, lines: [])
    precondition(progress.label == "48分のうち30分" && progress.fraction > 0.6)
    precondition(TranscriptionProgress(heard: 0, total: 60, lines: []).label == nil)
    precondition(TranscriptionProgress(heard: 2_860, total: 2_860, lines: []).label == "48分のうち48分")
  }
}
