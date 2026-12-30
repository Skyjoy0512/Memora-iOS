import Foundation

/// Questions about voices are asked once each, never again and again.
enum SpeakerNamingPreferences {
  private static let offeredKey = "memora.speakerNaming.offered"
  private static let askedKey = "memora.speakerNaming.askedPeople"
  private static let declinedSplitKey = "memora.speakerNaming.declinedSplit"
  private static let limit = 400

  static func wasOffered(_ meetingID: UUID) -> Bool { list(offeredKey).contains(meetingID.uuidString) }
  static func markOffered(_ meetingID: UUID) { add(meetingID.uuidString, to: offeredKey) }

  static func wasAsked(_ personID: UUID?) -> Bool { list(askedKey).contains(personID?.uuidString ?? "me") }
  static func markAsked(_ personID: UUID?) { add(personID?.uuidString ?? "me", to: askedKey) }

  static var declinedSplit: Bool {
    get { UserDefaults.standard.bool(forKey: declinedSplitKey) }
    set { UserDefaults.standard.set(newValue, forKey: declinedSplitKey) }
  }

  private static func list(_ key: String) -> [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }
  private static func add(_ value: String, to key: String) {
    guard !list(key).contains(value) else { return }
    UserDefaults.standard.set(Array((list(key) + [value]).suffix(limit)), forKey: key)
  }
}
