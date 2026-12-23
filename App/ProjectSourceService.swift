import Foundation

/// The external services whose official logo may replace the generic source
/// icon. A source is classified only from its kind or its URL host, never from
/// its title; unknown services keep the Lucide icon.
enum ProjectSourceService: String, CaseIterable, Sendable {
  case youtube
  case github
  case notion
  case figma

  var assetName: String { "service.\(rawValue)" }
  var displayName: String {
    switch self {
    case .youtube: "YouTube"
    case .github: "GitHub"
    case .notion: "Notion"
    case .figma: "Figma"
    }
  }

  static func resolve(isYouTubeKind: Bool, originalURL: URL?) -> ProjectSourceService? {
    if isYouTubeKind { return .youtube }
    guard let host = normalizedHost(originalURL) else { return nil }
    if matches(host, domains: ["youtube.com", "youtu.be"]) { return .youtube }
    if matches(host, domains: ["github.com"]) { return .github }
    if matches(host, domains: ["notion.so", "notion.site", "notion.com"]) { return .notion }
    if matches(host, domains: ["figma.com"]) { return .figma }
    return nil
  }

  static func normalizedHost(_ url: URL?) -> String? {
    guard let host = url?.host?.lowercased()
      .trimmingCharacters(in: CharacterSet(charactersIn: ".")), !host.isEmpty else { return nil }
    return host
  }

  /// Exact host or a real subdomain: `youtube.com.example.com` and
  /// `notyoutube.com` never match.
  static func matches(_ host: String, domains: [String]) -> Bool {
    domains.contains { host == $0 || host.hasSuffix("." + $0) }
  }
}
