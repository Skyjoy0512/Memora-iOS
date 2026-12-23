import Foundation

@main
struct FolderIconChecks {
  static func main() throws {
    precondition(FolderIcon.allCases.count == 18)
    precondition(Set(FolderIcon.allCases.map(\.rawValue)).count == 18)
    precondition(Set(FolderIcon.allCases.map(\.accessibilityName)).count == 18)
    precondition(FolderIcon.resolve("folder.smartphone") == .smartphone)
    for legacy in ["folder", "briefcase", "square.stack.3d.up", "unknown.value", ""] {
      precondition(FolderIcon.resolve(legacy) == .folder, "Legacy symbol must display the standard folder: \(legacy)")
    }
    // Older stored documents keep their symbol and display the standard glyph.
    let legacy = #"{"id":"11111111-1111-4111-8111-111111111111","name":"旧フォルダ","symbol":"square.stack.3d.up"}"#
    let decoded = try JSONDecoder().decode(MemoraSpace.self, from: Data(legacy.utf8))
    precondition(decoded.symbol == "square.stack.3d.up")
    precondition(decoded.folderIcon == .folder)
    // Backup serialization uses the same Codable model, so a selected symbol survives.
    var chosen = decoded
    chosen.symbol = FolderIcon.smartphone.rawValue
    let encoded = try JSONEncoder().encode(chosen)
    let restored = try JSONDecoder().decode(MemoraSpace.self, from: encoded)
    precondition(restored.symbol == "folder.smartphone")
    precondition(restored.folderIcon == .smartphone)
    // Every case has a template image set in the asset catalog.
    for icon in FolderIcon.allCases {
      let contents = URL(fileURLWithPath: "App/Assets.xcassets/FolderIcons/\(icon.assetName).imageset/Contents.json")
      let data = try Data(contentsOf: contents)
      let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
      let properties = json?["properties"] as? [String: Any]
      precondition(properties?["template-rendering-intent"] as? String == "template", "\(icon.assetName) must be a template asset")
      let images = json?["images"] as? [[String: Any]]
      precondition(images?.count == 3)
      for scale in ["1x", "2x", "3x"] {
        precondition(images?.contains { $0["scale"] as? String == scale } == true)
      }
    }
    print("FolderIconChecks: passed (18 template icons, Japanese VoiceOver names, legacy fallback without rewriting stored values, Codable/backup roundtrip)")
  }
}
