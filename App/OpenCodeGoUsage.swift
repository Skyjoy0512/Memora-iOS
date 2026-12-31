import Foundation

/// How much of an OpenCode Go plan is used. The plan has a five-hour, a weekly
/// and a monthly limit; the one closest to running out is what matters.
struct OpenCodeGoUsage: Equatable, Sendable {
  enum Window: String, CaseIterable, Sendable {
    case rolling, weekly, monthly

    var label: String {
      switch self {
      case .rolling: "5時間"
      case .weekly: "今週"
      case .monthly: "今月"
      }
    }
  }

  var window: Window
  var usedPercent: Int

  init?(data: Data) {
    guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let usage = object["usage"] as? [String: Any] else { return nil }
    let meters = Window.allCases.compactMap { window -> (Window, Int)? in
      guard let meter = usage[window.rawValue] as? [String: Any],
            let percent = (meter["percent"] as? NSNumber)?.intValue else { return nil }
      let isUsedUp = meter["status"] as? String == "rate-limited"
      return (window, isUsedUp ? 100 : min(100, max(0, percent)))
    }
    guard var tightest = meters.first else { return nil }
    // On a tie the longer window wins: it takes longer to come back.
    for meter in meters.dropFirst() where meter.1 >= tightest.1 { tightest = meter }
    window = tightest.0
    usedPercent = tightest.1
  }

  var summary: String {
    usedPercent >= 100 ? "\(window.label)の分を使い切りました" : "\(window.label)の残り \(100 - usedPercent)%"
  }
}
