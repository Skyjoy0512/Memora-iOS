import Foundation

@main
struct SpeakerVoiceChecks {
  static func main() {
    func line(_ id: String?, _ start: Double, _ length: Double, _ text: String = "明日までに用意しておきます", manual: String? = nil) -> TranscriptSegment {
      TranscriptSegment(id: UUID(), speaker: manual ?? "話者\(id ?? "")", speakerIsCertain: manual != nil, timestamp: start, text: text,
        endTime: start + length, speakerID: id, identificationStatus: manual != nil ? .manual : id == nil ? .unassigned : .anonymous)
    }
    // 声ごとにまとめる
    let talk = [line("1", 0, 6), line("2", 7, 3, "はい"), line("1", 11, 30), line("2", 42, 5), line(nil, 48, 4), line("3", 53, 4, manual: "佐藤")]
    let voices = SpeakerVoice.inRecord(talk)
    precondition(voices.map(\.id) == ["1", "2", "3"] && voices.map(\.name) == [nil, nil, "佐藤"])
    precondition(voices[0].seconds == 36 && voices[0].samples.map(\.timestamp) == [0], "長すぎる発言は聞く見本にしない")
    precondition(voices[1].samples.map(\.timestamp) == [42], "「はい」だけでは分からない")
    // 1行だけ直しても、声の名前は決まらない
    precondition(SpeakerVoice.inRecord([line("1", 0, 6), line("1", 7, 6, manual: "田中")])[0].name == nil)
    // 覚えるための長さ
    precondition(SpeakerVoice.clipSpans(of: "1", in: talk)!.reduce(0) { $0 + $1.end - $1.start } == 32)
    precondition(SpeakerVoice.clipSpans(of: "2", in: talk) == nil && SpeakerVoice.clipSpans(of: "9", in: talk) == nil, "短い声は覚えない")
    // 分け直し
    let again = SpeakerTranscriptAligner.realigned([line("1", 0, 4, manual: "自分"), line("2", 5, 4)],
      intervals: [SpeakerInterval(speakerID: "2", start: 0, end: 4.5), SpeakerInterval(speakerID: "1", start: 4.8, end: 9.5)], minimumDuration: 1)
    precondition(again.map(\.speakerID) == ["2", "1"] && again[0].speaker == "自分" && again[0].identificationStatus == .manual, "手で付けた名前は残り、番号だけ新しくなる")

    // 似ている声
    func axis(_ values: [Int: Float]) -> [Float] { var v = [Float](repeating: 0, count: 256); for (i, x) in values { v[i] = x }; return v }
    let quality = VoiceQualityMetadata(sampleDuration: 20, speechDuration: 15, peak: 0.5, rootMeanSquare: 0.1, clippedSampleCount: 0, detectedSpeakerCount: 1)
    func voice(_ embedding: [Float], enabled: Bool = true, version: String = "v1") -> SpeakerProfile {
      var p = SpeakerProfile(embeddingData: embedding, embeddingModelID: "m", embeddingModelVersion: version, embeddingDimension: 256,
        enrollmentDuration: 20, consentAt: .now, qualityMetadata: quality)
      p.isCurrentUser = false; p.personID = UUID(); p.isEnabled = enabled
      precondition(p.isValid); return p
    }
    func result(_ e: [String: [Float]], speech: Double = 20) -> SpeakerAnalysisResult {
      SpeakerAnalysisResult(intervals: [], embeddings: e, modelID: "m", modelVersion: "v1", eligibleSpeechDurations: e.mapValues { _ in speech })
    }
    func find(_ p: [SpeakerProfile], _ r: SpeakerAnalysisResult) -> [String: UUID] {
      KnownVoiceMatcher.suggestions(p, result: r, minimumSimilarity: 0.92, minimumLead: 0.08, minimumSpeech: 8)
    }
    let a = voice(axis([0: 1])), b = voice(axis([1: 1]))
    precondition(find([a, b], result(["1": axis([0: 1, 2: 0.1]), "2": axis([1: 1])])) == ["1": a.id, "2": b.id])
    precondition(find([a], result(["1": axis([0: 1, 1: 1])])).isEmpty, "似ていない声には言わない")
    precondition(find([a, voice(axis([0: 1, 3: 0.1]))], result(["1": axis([0: 1])])).isEmpty, "覚えた声どうしが似ている時は言わない")
    precondition(find([a], result(["1": axis([0: 1]), "2": axis([0: 1, 4: 0.1])])).isEmpty, "同じ人が2つの声になる時は言わない")
    precondition(find([a], result(["1": axis([0: 1])], speech: 5)).isEmpty, "短い声には言わない")
    precondition(find([voice(axis([0: 1]), enabled: false), voice(axis([0: 1]), version: "v0")], result(["1": axis([0: 1])])).isEmpty, "オフと古いモデルは使わない")
    var broken = a; broken.isCurrentUser = true; precondition(!broken.isValid, "自分とほかの人を取りちがえない")
    broken = a; broken.personID = nil; precondition(!broken.isValid)
    print("SpeakerVoiceChecks: passed")
  }
}
