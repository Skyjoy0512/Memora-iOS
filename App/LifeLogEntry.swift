import Foundation

struct LifeLogEntry: Identifiable, Hashable, Codable {
  var id: UUID
  var createdAt: Date
  var title: String
  var summary: String
  var source: LifeLogSource
  var meetingID: UUID?
  var kind = LifeLogKind.memo
  /// File name of the attached photo, inside the media folder.
  var photoFileName: String?
  var eventDate: Date?
  var locationName: String?
  /// How the entry got here. Defaults to a hand-made note for older data.
  var origin = LifeLogOrigin.manual
  /// The end of a stay, for a record that spans time. Absent otherwise.
  var endDate: Date?
  /// Where the record was made, rounded, when it came from location.
  var latitude: Double?
  var longitude: Double?
  var privacy = RecordPrivacy()
  /// Only an explicit selection establishes a person relationship.
  var personIDs: [UUID] = []
  /// The review question this entry answers, in the words that were asked.
  var promptQuestion: String?

  var occurredAt: Date { eventDate ?? createdAt }
}

extension LifeLogEntry {
  private enum CodingKeys: String, CodingKey {
    case id
    case createdAt
    case title
    case summary
    case source
    case meetingID
    case kind
    case photoFileName
    /// Legacy: the photo used to be stored inline in the entry.
    case photoData
    case eventDate
    case locationName
    case origin
    case endDate
    case latitude
    case longitude
    case privacy
    case personIDs
    case promptQuestion
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    createdAt = try container.decode(Date.self, forKey: .createdAt)
    title = try container.decode(String.self, forKey: .title)
    summary = try container.decode(String.self, forKey: .summary)
    source = try container.decode(LifeLogSource.self, forKey: .source)
    meetingID = try container.decodeIfPresent(UUID.self, forKey: .meetingID)
    kind = try container.decodeIfPresent(LifeLogKind.self, forKey: .kind) ?? .memo
    eventDate = try container.decodeIfPresent(Date.self, forKey: .eventDate)
    locationName = try container.decodeIfPresent(String.self, forKey: .locationName)
    origin = try container.decodeIfPresent(LifeLogOrigin.self, forKey: .origin) ?? .manual
    endDate = try container.decodeIfPresent(Date.self, forKey: .endDate)
    latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
    longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
    privacy = try container.decodeIfPresent(RecordPrivacy.self, forKey: .privacy) ?? Self.legacyPrivacy
    personIDs = Array(Set(try container.decodeIfPresent([UUID].self, forKey: .personIDs) ?? []))
      .sorted { $0.uuidString < $1.uuidString }
    promptQuestion = try container.decodeIfPresent(String.self, forKey: .promptQuestion)

    if let name = try container.decodeIfPresent(String.self, forKey: .photoFileName) {
      photoFileName = name
    } else if let legacy = try container.decodeIfPresent(Data.self, forKey: .photoData) {
      // Written out the first time the entry is read. A comparison decode must
      // not write a second copy of the same legacy photo.
      photoFileName = decoder.userInfo[Self.comparisonKey] != nil ? nil : MediaFiles.writePhoto(legacy)
    } else {
      photoFileName = nil
    }
  }

  /// Older entries have no privacy value; keep that missing value stable so a
  /// legacy payload decodes the same way every time it is compared.
  private static var legacyPrivacy: RecordPrivacy {
    var privacy = RecordPrivacy()
    privacy.updatedAt = Date(timeIntervalSince1970: 0)
    return privacy
  }

  private static let comparisonKey = CodingUserInfoKey(rawValue: "memora.lifelog.comparison")!

  /// Decodes a stored payload without the legacy inline-photo write side effect.
  static func comparable(from data: Data) -> LifeLogEntry? {
    let decoder = JSONDecoder()
    decoder.userInfo[comparisonKey] = true
    return try? decoder.decode(LifeLogEntry.self, from: data)
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(createdAt, forKey: .createdAt)
    try container.encode(title, forKey: .title)
    try container.encode(summary, forKey: .summary)
    try container.encode(source, forKey: .source)
    try container.encodeIfPresent(meetingID, forKey: .meetingID)
    try container.encode(kind, forKey: .kind)
    try container.encodeIfPresent(photoFileName, forKey: .photoFileName)
    try container.encodeIfPresent(eventDate, forKey: .eventDate)
    try container.encodeIfPresent(locationName, forKey: .locationName)
    try container.encode(origin, forKey: .origin)
    try container.encodeIfPresent(endDate, forKey: .endDate)
    try container.encodeIfPresent(latitude, forKey: .latitude)
    try container.encodeIfPresent(longitude, forKey: .longitude)
    try container.encode(privacy, forKey: .privacy)
    try container.encode(personIDs, forKey: .personIDs)
    try container.encodeIfPresent(promptQuestion, forKey: .promptQuestion)
  }
}
