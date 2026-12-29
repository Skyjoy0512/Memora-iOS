import ActivityKit
import Foundation

struct MemoraRecordingAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// Anchored so a live timer reads the real elapsed time, which excludes
    /// time spent paused.
    var startedAt: Date
    var isPaused: Bool
    /// The elapsed time frozen while paused, shown instead of a live timer.
    var pausedElapsed: TimeInterval
    /// The current recording title, so editing it can reach the live surface.
    var title: String
    /// The folder the recording goes to: its colour, and its name when the
    /// Lock Screen may show it. Missing in states written by older builds.
    var tone: String?
    var folderName: String?

    init(startedAt: Date, isPaused: Bool, pausedElapsed: TimeInterval = 0, title: String = "",
         tone: String? = nil, folderName: String? = nil) {
      self.startedAt = startedAt
      self.isPaused = isPaused
      self.pausedElapsed = pausedElapsed
      self.title = title
      self.tone = tone
      self.folderName = folderName
    }

    /// Lenient so a state written by an older build still decodes.
    init(from decoder: Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      startedAt = try container.decode(Date.self, forKey: .startedAt)
      isPaused = try container.decode(Bool.self, forKey: .isPaused)
      pausedElapsed = try container.decodeIfPresent(TimeInterval.self, forKey: .pausedElapsed) ?? 0
      title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
      tone = try container.decodeIfPresent(String.self, forKey: .tone)
      folderName = try container.decodeIfPresent(String.self, forKey: .folderName)
    }
  }

  var title: String
}
