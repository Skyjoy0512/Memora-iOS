import Foundation

/// Someone a recording can be tagged with, like a face in Photos. It may come
/// from the address book or be created here.
struct Person: Identifiable, Hashable, Codable {
  var id: UUID
  var name: String
  var note: String?
  /// The owner's own words about this person. Never sent to an AI, never shared.
  var memo: String? = nil
  /// Subjects the owner took off this person's page, and the names they gave.
  var hiddenTopics: [String]? = nil
  var topicNames: [String: String]? = nil
  var contactIdentifier: String?
  /// A small JPEG of the person, if one has been chosen.
  var photoData: Data? = nil
  var privacy = RecordPrivacy(classification: .personal)

  var effectivePrivacy: RecordPrivacy {
    var result = privacy
    result.protect(.personal)
    return result
  }
}

extension Person {
  private enum CodingKeys: String, CodingKey {
    case id, name, note, memo, hiddenTopics, topicNames, contactIdentifier, photoData, privacy
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    note = try container.decodeIfPresent(String.self, forKey: .note)
    memo = try container.decodeIfPresent(String.self, forKey: .memo)
    hiddenTopics = try container.decodeIfPresent([String].self, forKey: .hiddenTopics)
    topicNames = try container.decodeIfPresent([String: String].self, forKey: .topicNames)
    contactIdentifier = try container.decodeIfPresent(String.self, forKey: .contactIdentifier)
    photoData = try container.decodeIfPresent(Data.self, forKey: .photoData)
    privacy = try container.decodeIfPresent(RecordPrivacy.self, forKey: .privacy) ?? Self.legacyPrivacy
  }

  /// Older records have no privacy value. Give that missing value a stable
  /// timestamp so decoding the same legacy bytes twice stays equal.
  private static var legacyPrivacy: RecordPrivacy {
    var privacy = RecordPrivacy(classification: .personal)
    privacy.updatedAt = Date(timeIntervalSince1970: 0)
    return privacy
  }
}
