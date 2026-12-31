import Foundation

/// Matches the names on a calendar event with the people already known. A
/// calendar writes 「佐藤 花子」 where the app may hold 「佐藤」, so a family name
/// counts only when exactly one known person fits.
enum SpeakerInvitation {
  static func people(invited: [String], among people: [Person]) -> [Person] {
    var result: [Person] = []
    for name in invited {
      guard let match = match(name, among: people), !result.contains(where: { $0.id == match.id }) else { continue }
      result.append(match)
    }
    return result
  }

  static func newNames(invited: [String], among people: [Person]) -> [String] {
    var seen: Set<String> = []
    return invited.filter { match($0, among: people) == nil && seen.insert(key($0)).inserted }
  }

  private static func match(_ name: String, among people: [Person]) -> Person? {
    let wanted = key(name)
    guard !wanted.isEmpty else { return nil }
    if let exact = people.first(where: { key($0.name) == wanted }) { return exact }
    let close = people.filter {
      let known = key($0.name)
      return known.count >= 2 && (wanted.hasPrefix(known) || known.hasPrefix(wanted) && wanted.count >= 2)
    }
    return close.count == 1 ? close[0] : nil
  }

  private static func key(_ name: String) -> String {
    var value = name.folding(options: [.widthInsensitive, .caseInsensitive], locale: Locale(identifier: "ja_JP"))
      .filter { !$0.isWhitespace && $0 != "・" }
    for honorific in ["さん", "様", "さま"] where value.hasSuffix(honorific) && value.count > honorific.count + 1 {
      value.removeLast(honorific.count)
    }
    return value
  }
}
