import Foundation
import CryptoKit

/// A stable, process-independent digest. Swift's `Hasher` is seeded per launch,
/// so a revision stored with it would change after a restart; this one does not.
enum KnowledgeHash {
  static func digest(_ parts: [String]) -> String {
    var hasher = SHA256()
    for part in parts {
      hasher.update(data: Data(part.utf8))
      hasher.update(data: Data([0]))
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
  }
}
