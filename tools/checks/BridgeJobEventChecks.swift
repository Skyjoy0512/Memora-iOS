import Foundation

@main enum BridgeJobEventChecks {
  static func main() {
    // Claude/OpenCode publish the full accumulated text; each snapshot replaces
    // the previous one and a duplicate snapshot is only activity.
    var streaming = BridgeJobEventState()
    precondition(streaming.consume(line: ": progress") == .activity)
    precondition(streaming.consume(line: #"data: {"type":"status","status":"running"}"#) == .activity)
    precondition(streaming.consume(line: #"data: {"type":"text","text":"こんにちは"}"#) == .text("こんにちは"))
    precondition(streaming.consume(line: #"data: {"type":"text","text":"こんにちは世界"}"#) == .text("こんにちは世界"))
    precondition(streaming.consume(line: #"data: {"type":"text","text":"こんにちは世界"}"#) == .activity)
    precondition(streaming.publishedText == "こんにちは世界")
    // The final result is trimmed and published by the caller only when it
    // differs from the last partial snapshot.
    precondition(streaming.consume(line: #"data: {"type":"result","text":"こんにちは世界"}"#) == .activity)
    precondition(streaming.consume(line: #"data: {"type":"done","status":"completed"}"#) == .done)
    precondition(streaming.consume(line: "data: [DONE]") == .none)
    precondition(streaming.doneStatus == "completed" && streaming.resultText == "こんにちは世界")

    // Codex emits no partial text; the result event still yields a terminal
    // answer without any fabricated streaming preview.
    var codex = BridgeJobEventState()
    precondition(codex.consume(line: #"data: {"type":"status","status":"running"}"#) == .activity)
    precondition(codex.consume(line: #"data: {"type":"result","text":"回答"}"#) == .activity)
    precondition(codex.consume(line: #"data: {"type":"done","status":"completed"}"#) == .done)
    precondition(codex.publishedText == nil && codex.latestText == "回答" && codex.resultText == "回答")

    // An error followed by a failed terminal status carries the server reason.
    var failed = BridgeJobEventState()
    precondition(failed.consume(line: #"data: {"type":"error","error":"agent-unavailable:missing"}"#) == .activity)
    precondition(failed.consume(line: #"data: {"type":"done","status":"failed"}"#) == .done)
    precondition(failed.errorMessage == "agent-unavailable:missing" && failed.doneStatus == "failed")

    // A stream that closes without a done event (old Bridge, proxy cut, missing
    // result) reports no terminal status so the caller polls the same job.
    var cut = BridgeJobEventState()
    _ = cut.consume(line: #"data: {"type":"text","text":"途中"}"#)
    precondition(cut.doneStatus == nil)
    var empty = BridgeJobEventState()
    precondition(empty.consume(line: "data: [DONE]") == .none && empty.doneStatus == nil)
    precondition(empty.consume(line: "data: {not json}") == .none)
    precondition(empty.consume(line: "event: ping") == .none)

    print("BridgeJobEventChecks: PASS; full-snapshot text replacement, duplicate suppression, Codex result-only terminal, failure reason, incomplete stream fallback")
  }
}
