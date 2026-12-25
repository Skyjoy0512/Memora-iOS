import SwiftUI

/// Long-running work shares the conversation's quiet, text-only indicator.
struct WorkingStatus: View {
  var label: String
  var startedAt: Date?
  var pattern: PixelLoader.Pattern = .drive

  var body: some View {
    ConversationStatusLine(label: label, since: startedAt)
  }
}

/// Seconds since a moment, ticking: 12秒, then 1分12秒.
struct ElapsedText: View {
  var since: Date

  var body: some View {
    TimelineView(.periodic(from: since, by: 1)) { context in
      Text(Self.format(context.date.timeIntervalSince(since)))
    }
  }

  static func format(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds))
    if total < 60 { return "\(total)秒" }
    return "\(total / 60)分\(total % 60)秒"
  }
}
