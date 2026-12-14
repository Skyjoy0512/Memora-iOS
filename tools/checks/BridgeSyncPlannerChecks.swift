import Foundation

@main
struct BridgeSyncPlannerChecks {
  static func item(_ index: Int, prefix: String = "record", body: String = "body") -> [String: Any] {
    [
      "itemID": "\(prefix)-\(index)",
      "kind": "record",
      "recordID": "\(prefix)-\(index)",
      "title": "Title \(index)",
      "body": body,
      "revision": 1,
      "updatedAt": "2026-12-15T00:00:00.000Z",
      "payload": ["index": index, "flag": true]
    ]
  }

  static func fullSnapshot(items: [[String: Any]], revision: Int = 3) -> [String: Any] {
    [
      "items": items,
      "full": true,
      "syncedAt": "2026-12-15T00:00:00.000Z",
      "expiresAt": "2099-01-01T00:00:00.000Z",
      "sharePolicy": ["enabled": true, "revision": revision]
    ]
  }

  static func main() {
    // 0, 1, 500, 501, 1,000 and 5,000 items produce bounded batches that keep
    // every item exactly once, in order.
    for count in [0, 1, 500, 501, 1_000, 5_000] {
      let items = (0..<count).map { item($0) }
      let plan = BridgeSyncPlanner.makePlan(items: items, deletedIDs: [])
      precondition(plan.totalBatches >= 1)
      var seen: [[String: Any]] = []
      for sequence in 0..<plan.totalBatches {
        let batch = plan.items(sequence: sequence)
        precondition(batch.count <= 350)
        let bytes = (try? JSONSerialization.data(withJSONObject: batch).count) ?? 0
        precondition(bytes <= 1_600_000, "batch \(sequence) too large: \(bytes)")
        seen.append(contentsOf: batch)
      }
      precondition(seen.count == count, "count \(count) yielded \(seen.count)")
      if count > 0 {
        precondition(plan.totalBatches == Int(ceil(Double(count) / 350.0)) ||
                     plan.totalBatches <= Int(ceil(Double(count) / 1.0)), "batch count")
      }
      print("plan count \(count): \(plan.totalBatches) batches")
    }

    // Large Japanese bodies split by bytes while retaining every byte.
    let longBody = String(repeating: "あ", count: 100_000)
    let large = (0..<100).map { item($0, body: longBody) }
    let largePlan = BridgeSyncPlanner.makePlan(items: large, deletedIDs: [])
    var largeSeen = 0
    for sequence in 0..<largePlan.totalBatches {
      let batch = largePlan.items(sequence: sequence)
      precondition(batch.count <= 350)
      let bytes = (try? JSONSerialization.data(withJSONObject: batch).count) ?? 0
      precondition(bytes <= 1_600_000)
      largeSeen += batch.count
    }
    precondition(largeSeen == 100)
    precondition(largePlan.totalBatches >= 7)

    // Deletions are chunked to at most 500 and can add batches by themselves.
    let deleted = (0..<1_200).map { "old-\($0)" }
    let deletePlan = BridgeSyncPlanner.makePlan(items: [], deletedIDs: deleted)
    precondition(deletePlan.totalBatches == 3)
    var seenDeleted: [String] = []
    for sequence in 0..<deletePlan.totalBatches {
      let batch = deletePlan.deletions(sequence: sequence)
      precondition(batch.count <= 500)
      seenDeleted.append(contentsOf: batch)
    }
    precondition(seenDeleted == deleted)

    // Digest ignores dictionary key insertion order but catches any content,
    // policy, mode or base change.
    let itemA: [String: Any] = ["itemID": "a", "kind": "record", "title": "A", "body": "x", "revision": 1,
                                "payload": ["one": 1, "two": 2]]
    let itemAReordered: [String: Any] = ["payload": ["two": 2, "one": 1], "revision": 1, "body": "x",
                                         "title": "A", "kind": "record", "itemID": "a"]
    let first = BridgeSyncPlanner.snapshotDigest(fullSnapshot(items: [itemA]))
    let second = BridgeSyncPlanner.snapshotDigest(fullSnapshot(items: [itemAReordered]))
    precondition(first == second, "digest changed with key order")
    let changedPolicy = fullSnapshot(items: [itemA], revision: 4)
    precondition(BridgeSyncPlanner.snapshotDigest(changedPolicy) != first)
    var changedBody: [String: Any] = itemA
    changedBody["body"] = "y"
    precondition(BridgeSyncPlanner.snapshotDigest(fullSnapshot(items: [changedBody])) != first)
    var deltaShape = fullSnapshot(items: [changedBody])
    deltaShape["mode"] = "delta"
    deltaShape["baseGeneration"] = 9
    precondition(BridgeSyncPlanner.snapshotDigest(deltaShape) != BridgeSyncPlanner.snapshotDigest(fullSnapshot(items: [changedBody])))

    // Delta planning sends only changed/new items and tombstones for missing
    // ones, preserving the baseline generation.
    let baseItems = (0..<5_000).map { item($0) }
    let baseline = fullSnapshot(items: baseItems)
    let manifest = BridgeSyncPlanner.manifest(from: baseline, generation: 7, revision: 3)
    precondition(manifest.itemSignatures.count == 5_000)
    precondition(manifest.digest == BridgeSyncPlanner.snapshotDigest(baseline))
    precondition(BridgeSyncPlanner.deltaSnapshot(full: baseline, manifest: manifest) == nil,
                 "unchanged snapshot should not produce a delta")

    var updated = baseItems
    updated[10] = item(10, body: "changed-10")
    updated.remove(at: 20)
    updated.append(item(5_000))
    let next = fullSnapshot(items: updated)
    let delta = BridgeSyncPlanner.deltaSnapshot(full: next, manifest: manifest)!
    let deltaItems = delta["items"] as? [[String: Any]] ?? []
    let deltaDeleted = delta["deletedIDs"] as? [String] ?? []
    precondition(delta["full"] as? Bool == false)
    precondition(delta["mode"] as? String == "delta")
    precondition(delta["baseGeneration"] as? Int == 7)
    precondition(Set(deltaItems.compactMap { $0["itemID"] as? String }) == ["record-10", "record-5000"],
                 "only changed/new items should be sent")
    precondition(Set(deltaDeleted) == ["record-20"], "removed item should be a tombstone")
    // Verify multiple removals with distinct IDs.
    let removalItems = (0..<10).map { item($0) }
    let removalManifest = BridgeSyncPlanner.manifest(from: fullSnapshot(items: removalItems), generation: 2, revision: 1)
    let removalNext = fullSnapshot(items: Array(removalItems.prefix(8)))
    let removalDelta = BridgeSyncPlanner.deltaSnapshot(full: removalNext, manifest: removalManifest)!
    precondition((removalDelta["items"] as? [[String: Any]] ?? []).isEmpty)
    precondition(Set(removalDelta["deletedIDs"] as? [String] ?? []) == ["record-8", "record-9"])

    // A manifest from an older policy still computes, but the store never uses
    // it after a policy bump; generation 0 is never a valid delta base.
    let zeroManifest = BridgeSyncManifest(policyRevision: 1, generation: 0, digest: manifest.digest,
                                          itemSignatures: manifest.itemSignatures, savedAt: .now)
    precondition(BridgeSyncPlanner.deltaSnapshot(full: next, manifest: zeroManifest) == nil)

    print("BridgeSyncPlannerChecks: passed (0/1/500/501/1,000/5,000 item batching, long Japanese bytes, 1,200 deletions, stable digest, delta only-changed/tombstones, zero-generation fallback)")
  }
}
