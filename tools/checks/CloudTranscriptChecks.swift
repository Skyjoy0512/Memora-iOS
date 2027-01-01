import Foundation

@main struct CloudTranscriptChecks {
  static func main() throws {
    let openAI = Data(#"{"text":"はい。はい。","segments":[{"start":2.1,"end":2.4,"text":"はい。"},{"start":902,"end":903,"text":"はい。"}]}"#.utf8)
    let parts = try CloudTranscriptDecoder.openAI(openAI, language: "ja")
    precondition(parts.count == 2 && parts[1].timestamp == 902 && parts[1].endTime == 903)
    precondition(parts.allSatisfy { !$0.speakerIsCertain && $0.recognitionConfidence == nil })
    precondition(parts[0].recognitionModel == "whisper-1")
    let silence = try CloudTranscriptDecoder.openAI(Data("""
      {"text":"はい。","segments":[
        {"start":0,"end":1,"text":"無音","no_speech_prob":0.9,"avg_logprob":-2.0},
        {"start":1,"end":2,"text":"発話","no_speech_prob":0.9,"avg_logprob":-0.2}
      ]}
      """.utf8), language: "ja")
    precondition(silence.count == 1 && silence[0].text == "発話")
    let partialScores = try CloudTranscriptDecoder.openAI(Data("""
      {"text":"はい。","segments":[
        {"start":0,"end":1,"text":"採点なし"},
        {"start":1,"end":2,"text":"無音確率のみ","no_speech_prob":0.9},
        {"start":2,"end":3,"text":"対数確率のみ","avg_logprob":-2.0},
        {"start":3,"end":4,"text":"null値","no_speech_prob":null,"avg_logprob":null}
      ]}
      """.utf8), language: "ja")
    let partialTexts = ["採点なし", "無音確率のみ", "対数確率のみ", "null値"]
    precondition(partialScores.map(\.text) == partialTexts)
    let thresholds = try CloudTranscriptDecoder.openAI(Data("""
      {"text":"はい。","segments":[
        {"start":0,"end":1,"text":"無音確率しきい値","no_speech_prob":0.6,"avg_logprob":-2.0},
        {"start":1,"end":2,"text":"無音確率未満","no_speech_prob":0.5,"avg_logprob":-2.0},
        {"start":2,"end":3,"text":"対数確率しきい値","no_speech_prob":0.9,"avg_logprob":-1.0},
        {"start":3,"end":4,"text":"しきい値超え","no_speech_prob":0.61,"avg_logprob":-1.01}
      ]}
      """.utf8), language: "ja")
    let thresholdTexts = ["無音確率しきい値", "無音確率未満", "対数確率しきい値"]
    precondition(thresholds.map(\.text) == thresholdTexts)
    let outOfRange = try CloudTranscriptDecoder.openAI(Data("""
      {"text":"はい。","segments":[
        {"start":0,"end":1,"text":"確率過大","no_speech_prob":1.2,"avg_logprob":-2.0},
        {"start":1,"end":2,"text":"確率負数","no_speech_prob":-0.1,"avg_logprob":-2.0},
        {"start":2,"end":3,"text":"確率極大","no_speech_prob":1e308,"avg_logprob":-2.0}
      ]}
      """.utf8), language: "ja")
    precondition(outOfRange.map(\.text) == ["確率過大", "確率負数", "確率極大"])
    let nonFinite = Data("""
      {"text":"はい。","segments":[
        {"start":0,"end":1,"text":"非有限な無音確率","no_speech_prob":1e400,"avg_logprob":-2.0}
      ]}
      """.utf8)
    do {
      let decoded = try CloudTranscriptDecoder.openAI(nonFinite, language: "ja")
      precondition(decoded.count == 1 && decoded[0].text == "非有限な無音確率")
    } catch is DecodingError {
      // JSON cannot spell NaN or infinity; refusing the overflowing literal is
      // the decoder-supported outcome and still keeps it out of the silence path.
    }
    for missing in [
      #"{"text":"必須","segments":[{"start":0,"end":1,"no_speech_prob":0.9,"avg_logprob":-2.0}]}"#,
      #"{"text":"必須","segments":[{"text":"開始なし","end":1,"no_speech_prob":0.9,"avg_logprob":-2.0}]}"#,
      #"{"text":"必須","segments":[{"start":0,"text":"終了なし","no_speech_prob":0.9,"avg_logprob":-2.0}]}"#
    ] {
      do {
        _ = try CloudTranscriptDecoder.openAI(Data(missing.utf8), language: "ja")
        preconditionFailure("Missing required OpenAI field accepted")
      } catch is DecodingError { }
    }
    for invalid in [
      #"{"text":"逆転","segments":[{"start":2,"end":1,"text":"逆転","no_speech_prob":0.9,"avg_logprob":-2.0}]}"#,
      #"{"text":"負数","segments":[{"start":-1,"end":1,"text":"負数","no_speech_prob":0.9,"avg_logprob":-2.0}]}"#
    ] {
      do {
        _ = try CloudTranscriptDecoder.openAI(Data(invalid.utf8), language: "ja")
        preconditionFailure("Silence scores hid invalid timing")
      } catch CloudTranscriptDecoder.Failure.invalidResponse { }
    }
    let deepgram = Data(#"{"results":{"utterances":[{"start":3,"end":4,"speaker":1,"confidence":0.6,"transcript":"いいえ"},{"start":1,"end":2,"transcript":"確認"}]}}"#.utf8)
    let diarized = try CloudTranscriptDecoder.deepgram(deepgram, language: "ja")
    precondition(diarized[0].timestamp == 1 && diarized[0].speakerID == nil)
    precondition(diarized[1].speakerID == "deepgram:1" && !diarized[1].speakerIsCertain)
    precondition(diarized[1].identificationStatus == .anonymous && diarized[1].recognitionConfidence == 0.6)
    let encoded = try JSONEncoder().encode(diarized)
    let decoded = try JSONDecoder().decode([TranscriptSegment].self, from: encoded)
    precondition(decoded == diarized)
    let old = Data("""
      {"id":"00000000-0000-0000-0000-000000000001","speaker":"話者","speakerIsCertain":false,"timestamp":1,"text":"既存の記録"}
      """.utf8)
    let restored = try JSONDecoder().decode(TranscriptSegment.self, from: old)
    precondition(restored.recognitionEngine == nil && restored.text == "既存の記録")
    for invalid in [
      #"{"text":"時刻なし"}"#,
      #"{"text":"逆転","segments":[{"start":2,"end":1,"text":"逆転"}]}"#,
      #"{"text":"負数","segments":[{"start":-1,"end":1,"text":"負数"}]}"#
    ] {
      do { _ = try CloudTranscriptDecoder.openAI(Data(invalid.utf8), language: "ja"); preconditionFailure("Invalid timing accepted") }
      catch CloudTranscriptDecoder.Failure.invalidResponse { }
    }
    for invalid in [
      #"{"results":{"channels":[{"alternatives":[{"transcript":"時刻なし"}]}]}}"#,
      #"{"results":{"utterances":[{"start":0,"end":1,"transcript":"不正","confidence":1.1}]}}"#
    ] {
      do { _ = try CloudTranscriptDecoder.deepgram(Data(invalid.utf8), language: "ja"); preconditionFailure("Invalid response accepted") }
      catch CloudTranscriptDecoder.Failure.invalidResponse { }
    }
    let silent = try CloudTranscriptDecoder.openAI(Data(#"{"text":"","segments":[]}"#.utf8), language: "ja")
    precondition(silent.isEmpty)
    // gpt-transcribe: text and detected languages only; the cut gives the time.
    let gpt = try CloudTranscriptDecoder.gptTranscribe(
      Data(#"{"text":" こんにちは。 ","languages":[{"code":"ja"}]}"#.utf8),
      language: "en", start: 120, end: 140)
    precondition(gpt.count == 1 && gpt[0].text == "こんにちは。")
    precondition(gpt[0].timestamp == 120 && gpt[0].endTime == 140)
    precondition(gpt[0].recognitionModel == "gpt-transcribe" && gpt[0].recognitionEngine == "openAI")
    precondition(gpt[0].recognitionLanguage == "ja" && gpt[0].speaker == "話者" && !gpt[0].speakerIsCertain)
    let gptFallbackLanguage = try CloudTranscriptDecoder.gptTranscribe(
      Data(#"{"text":"Oui."}"#.utf8), language: "fr", start: 0, end: 2)
    precondition(gptFallbackLanguage.first?.recognitionLanguage == "fr")
    let gptEmpty = try CloudTranscriptDecoder.gptTranscribe(
      Data(#"{"text":"  ","languages":[]}"#.utf8), language: "ja", start: 0, end: 20)
    precondition(gptEmpty.isEmpty)
    for invalid in [
      #"{"languages":[{"code":"ja"}]}"#,
      #"{"text":"時刻逆転","languages":[]}"#
    ] {
      do {
        if invalid.contains("時刻逆転") {
          _ = try CloudTranscriptDecoder.gptTranscribe(Data(invalid.utf8), language: "ja", start: 4, end: 3)
        } else {
          _ = try CloudTranscriptDecoder.gptTranscribe(Data(invalid.utf8), language: "ja", start: 0, end: 2)
        }
        preconditionFailure("Invalid gpt-transcribe response accepted")
      } catch is DecodingError { }
      catch CloudTranscriptDecoder.Failure.invalidResponse { }
    }
    // Pieces end in a pause, one person's turn at a time where the voices allow
    // it; an unbroken stretch is cut at its quietest moment, never at 20 sharp.
    func levels(_ parts: [(seconds: Double, level: Float)]) -> [Float] {
      parts.flatMap { Array(repeating: $0.level, count: Int(($0.seconds / 0.05).rounded())) }
    }
    let turns = levels([(6, -20), (1, -60), (9, -22), (0.8, -58), (12, -20)])
    let pieces = CloudTranscriptionChunkPlan.plan(levels: turns, duration: 28.8)
    precondition(pieces.count == 3 && (6...7).contains(pieces[1].start) && (16...16.8).contains(pieces[2].start), "\(pieces)")
    let breath = levels([(14, -20), (0.3, -35), (15.7, -20)])
    let unbroken = CloudTranscriptionChunkPlan.plan(levels: breath, duration: 30)
    precondition(unbroken.count == 2 && (14...14.3).contains(unbroken[1].start), "\(unbroken)")
    for (values, total) in [(turns, 28.8), (breath, 30), (levels([(125, -20)]), 125), (levels([(3, -20)]), 3)] {
      let plan = CloudTranscriptionChunkPlan.plan(levels: values, duration: total)
      precondition(plan.allSatisfy { $0.duration <= 20.000_1 && $0.duration > 0 } && plan[0].start == 0)
      precondition(zip(plan, plan.dropFirst()).allSatisfy { abs($0.start + $0.duration - $1.start) < 0.000_1 })
      precondition(abs(plan.last!.start + plan.last!.duration - total) < 0.06)
    }
    precondition(CloudTranscriptionChunkPlan.plan(levels: [], duration: 48).count == 3)
    let timeline = VoiceActivityTimeline(ranges: [.init(start: 0.5, duration: 5)])
    precondition(CloudTranscriptionChunkPlan.spoken(pieces, in: timeline).count == 1)

    // A busy server is asked again, a refused request is not.
    precondition(CloudTranscriptionChunkPlan.retryDelay(status: 429, retryAfter: "7", attempt: 0) == 7)
    precondition(CloudTranscriptionChunkPlan.retryDelay(status: 503, retryAfter: nil, attempt: 2) == 4)
    precondition(CloudTranscriptionChunkPlan.retryDelay(status: 503, retryAfter: nil, attempt: 3) == nil)
    precondition([200, 400, 401, 404].allSatisfy { CloudTranscriptionChunkPlan.retryDelay(status: $0, retryAfter: nil, attempt: 0) == nil })

    // The new model is a choice until shortly before the old one stops.
    let suite = "memora.openai.model.checks"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    let before = OpenAITranscriptionModel.switchDate.addingTimeInterval(-1)
    precondition(OpenAITranscriptionModel.active(at: before, defaults: defaults) == .whisper1)
    precondition(OpenAITranscriptionModel.active(at: OpenAITranscriptionModel.switchDate, defaults: defaults) == .gptTranscribe)
    defaults.set(true, forKey: OpenAITranscriptionModel.triesNewModelKey)
    precondition(OpenAITranscriptionModel.active(at: before, defaults: defaults) == .gptTranscribe)
    defaults.removePersistentDomain(forName: suite)
    let fixed = CloudTranscriptionChunkPlan.plan(duration: 48)
    precondition(fixed.map(\.start) == [0, 20, 40] && fixed.map(\.duration) == [20, 20, 8])
    precondition(CloudTranscriptionChunkPlan.keywords(["Memora", " Memora ", "A\nB", "<tag>", ""]) == ["Memora", "A B", "tag"])
    print("CloudTranscriptChecks: PASS. Provider fixtures, repeated utterances, exact times, anonymous speakers, optional confidence, required fields, Whisper silence scores, gpt-transcribe text/language response, pieces cut at pauses, retries, model switch, keyword sanitization, legacy Codable, malformed timing refusal. No external API called.")
  }
}
