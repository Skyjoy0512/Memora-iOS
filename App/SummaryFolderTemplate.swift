import Foundation

/// The summary instruction a person tied to a folder. One folder has one.
enum SummaryFolderTemplate {
  static let storageKey = "memora.summary.folderTemplates"

  static func templateID(for folderID: UUID?, in defaults: UserDefaults = .standard) -> String? {
    folderID.flatMap { (defaults.dictionary(forKey: storageKey) as? [String: String])?[$0.uuidString] }
  }

  static func folderID(for templateID: String, in defaults: UserDefaults = .standard) -> UUID? {
    (defaults.dictionary(forKey: storageKey) as? [String: String])?
      .filter { $0.value == templateID }.keys.sorted().first.flatMap(UUID.init(uuidString:))
  }

  static func set(_ templateID: String, for folderID: UUID?, in defaults: UserDefaults = .standard) {
    var stored = defaults.dictionary(forKey: storageKey) as? [String: String] ?? [:]
    stored = stored.filter { $0.value != templateID }
    if let folderID { stored[folderID.uuidString] = templateID }
    defaults.set(stored, forKey: storageKey)
  }
}
