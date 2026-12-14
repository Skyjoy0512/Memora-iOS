import CryptoKit
import Foundation

/// Pure planning and hashing for mirror sync. Keeping this separate from the
/// network store lets 5,000-item batching and delta decisions run in host tests.
enum BridgeSyncPlanner {
  struct Plan {
    var itemBatches: [[[String: Any]]]
    var deletionBatches: [[String]]
    var totalBatches: Int

    func items(sequence: Int) -> [[String: Any]] {
      sequence < itemBatches.count ? itemBatches[sequence] : []
    }

    func deletions(sequence: Int) -> [String] {
      sequence < deletionBatches.count ? deletionBatches[sequence] : []
    }
  }

  static func makePlan(items: [[String: Any]], deletedIDs: [String]) -> Plan {
    var itemBatches: [[[String: Any]]] = []
    var current: [[String: Any]] = []
    var bytes = 0
    for item in items {
      let size = (try? JSONSerialization.data(withJSONObject: item).count) ?? 1
      if !current.isEmpty && (current.count >= 350 || bytes + size > 1_500_000) {
        itemBatches.append(current)
        current = []
        bytes = 0
      }
      current.append(item)
      bytes += size
    }
    if !current.isEmpty { itemBatches.append(current) }
    var deletionBatches: [[String]] = []
    var index = 0
    while index < deletedIDs.count {
      let end = min(index + 500, deletedIDs.count)
      deletionBatches.append(Array(deletedIDs[index..<end]))
      index = end
    }
    let total = max(1, itemBatches.count, deletionBatches.count)
    return Plan(itemBatches: itemBatches, deletionBatches: deletionBatches, totalBatches: total)
  }

  static func snapshotDigest(_ snapshot: [String: Any]) -> String {
    var hasher = SHA256()
    let items = snapshot["items"] as? [[String: Any]] ?? []
    let deleted = snapshot["deletedIDs"] as? [String] ?? []
    let policy = snapshot["sharePolicy"] as? [String: Any] ?? [:]
    let policyRevision = policy["revision"] as? Int ?? 0
    let full = snapshot["full"] as? Bool ?? true
    let mode = snapshot["mode"] as? String ?? "full"
    let baseGeneration = snapshot["baseGeneration"] as? Int ?? 0
    hasher.update(data: Data("v1|\(full)|\(mode)|\(baseGeneration)|\(policyRevision)\n".utf8))
    for item in items {
      if let data = try? JSONSerialization.data(withJSONObject: item, options: [.sortedKeys]) {
        hasher.update(data: data)
        hasher.update(data: Data([0x0a]))
      }
    }
    for id in deleted {
      hasher.update(data: Data("d:\(id)\n".utf8))
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
  }

  static func itemIDs(_ snapshot: [String: Any]) -> Set<String> {
    let items = snapshot["items"] as? [[String: Any]] ?? []
    return Set(items.compactMap { $0["itemID"] as? String })
  }

  static func manifest(from snapshot: [String: Any], generation: Int, revision: Int) -> BridgeSyncManifest {
    let items = snapshot["items"] as? [[String: Any]] ?? []
    var signatures: [String: String] = [:]
    for item in items {
      guard let id = item["itemID"] as? String, let hash = itemSignature(item) else { continue }
      signatures[id] = hash
    }
    return BridgeSyncManifest(policyRevision: revision, generation: generation,
                              digest: snapshotDigest(snapshot), itemSignatures: signatures,
                              savedAt: .now)
  }

  static func deltaSnapshot(full: [String: Any], manifest: BridgeSyncManifest?) -> [String: Any]? {
    guard let manifest, manifest.generation > 0 else { return nil }
    let items = full["items"] as? [[String: Any]] ?? []
    let existingDeleted = full["deletedIDs"] as? [String] ?? []
    var changed: [[String: Any]] = []
    var currentIDs = Set<String>()
    for item in items {
      guard let id = item["itemID"] as? String else { continue }
      currentIDs.insert(id)
      guard let hash = itemSignature(item) else {
        changed.append(item)
        continue
      }
      if manifest.itemSignatures[id] != hash { changed.append(item) }
    }
    var deleted = existingDeleted
    var seen = Set(existingDeleted)
    for id in manifest.itemSignatures.keys where !currentIDs.contains(id) {
      if seen.insert(id).inserted { deleted.append(id) }
    }
    guard !changed.isEmpty || !deleted.isEmpty else { return nil }
    var delta = full
    delta["items"] = changed
    if !deleted.isEmpty { delta["deletedIDs"] = deleted }
    delta["full"] = false
    delta["mode"] = "delta"
    delta["baseGeneration"] = manifest.generation
    return delta
  }

  private static func itemSignature(_ item: [String: Any]) -> String? {
    guard let data = try? JSONSerialization.data(withJSONObject: item, options: [.sortedKeys]) else {
      return nil
    }
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }
}
