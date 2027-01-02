import Foundation

extension RecordKind {
  /// Compares two stored payloads by the record they decode to, not by the
  /// exact JSON bytes. Older builds wrote fewer fields, so a record that only
  /// gained default values must still count as unchanged; its stored row bytes
  /// and ledger timestamp stay as they were.
  func payloadsEquivalent(_ lhs: Data, _ rhs: Data) -> Bool {
    if RecordJSONArray.equivalent(lhs, rhs) { return true }
    switch self {
    case .meeting:
      return false
    case .task:
      return decodedEqual(MemoraTask.self, lhs, rhs)
    case .folder:
      return decodedEqual(MemoraSpace.self, lhs, rhs)
    case .person:
      return decodedEqual(Person.self, lhs, rhs)
    case .journal:
      guard let left = LifeLogEntry.comparable(from: lhs),
            let right = LifeLogEntry.comparable(from: rhs) else { return false }
      return left == right
    case .source:
      return decodedEqual(ProjectSource.self, lhs, rhs)
    case .document:
      return decodedEqual(MemoraDocument.self, lhs, rhs)
    case .folderChat:
      return decodedEqual(ProjectChatThread.self, lhs, rhs)
    }
  }

  private func decodedEqual<T: Decodable & Equatable>(_ type: T.Type, _ lhs: Data, _ rhs: Data) -> Bool {
    let decoder = JSONDecoder()
    guard let left = try? decoder.decode(type, from: lhs),
          let right = try? decoder.decode(type, from: rhs) else { return false }
    return left == right
  }
}
