import Foundation
import Observation

struct BridgeShareSettings: Codable, Hashable, Sendable {
  enum FolderSelection: String, Codable, Sendable {
    case none
    case all
    case selected
  }

  var isEnabled = false
  var includeTranscripts = true
  var includeSummaries = true
  var includeNotes = false
  var includeKnowledge = false
  var includeTasks = false
  var includeDocuments = false
  var includePeople = false
  var folderIDs: [UUID] = []
  /// Unselected, all folders, or the explicit folder list. An empty list used
  /// to mean all folders; it now means unselected until the person chooses.
  var folderSelection: FolderSelection = .none
  /// A policy revision orders share-policy changes so an older sync cannot
  /// re-enable sharing after the person stopped or narrowed it.
  var policyRevision = 1
  /// A stop request that has not reached the Bridge yet.
  var pendingRemoval = false
  /// A changed enabled policy must revoke the old mirror before rebuilding.
  var pendingRevocation = false
  /// The current scope has not yet been confirmed on the Bridge.
  var pendingSync = false
  /// Digest of the last snapshot the Bridge confirmed.
  var lastSyncedDigest: String?

  init() {}

  private enum CodingKeys: String, CodingKey {
    case isEnabled, includeTranscripts, includeSummaries, includeNotes, includeKnowledge
    case includeTasks, includeDocuments, includePeople, folderIDs, folderSelection, policyRevision
    case pendingRemoval, pendingRevocation, pendingSync, lastSyncedDigest
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
    includeTranscripts = try values.decodeIfPresent(Bool.self, forKey: .includeTranscripts) ?? true
    includeSummaries = try values.decodeIfPresent(Bool.self, forKey: .includeSummaries) ?? true
    includeNotes = try values.decodeIfPresent(Bool.self, forKey: .includeNotes) ?? false
    includeKnowledge = try values.decodeIfPresent(Bool.self, forKey: .includeKnowledge) ?? false
    includeTasks = try values.decodeIfPresent(Bool.self, forKey: .includeTasks) ?? false
    includeDocuments = try values.decodeIfPresent(Bool.self, forKey: .includeDocuments) ?? false
    includePeople = try values.decodeIfPresent(Bool.self, forKey: .includePeople) ?? false
    folderIDs = try values.decodeIfPresent([UUID].self, forKey: .folderIDs) ?? []
    let hadSelection = values.contains(.folderSelection)
    let savedRevision = try values.decodeIfPresent(Int.self, forKey: .policyRevision) ?? 1
    policyRevision = savedRevision
    pendingRemoval = try values.decodeIfPresent(Bool.self, forKey: .pendingRemoval) ?? false
    pendingRevocation = try values.decodeIfPresent(Bool.self, forKey: .pendingRevocation) ?? false
    pendingSync = try values.decodeIfPresent(Bool.self, forKey: .pendingSync) ?? false
    lastSyncedDigest = try values.decodeIfPresent(String.self, forKey: .lastSyncedDigest)
    if hadSelection {
      folderSelection = try values.decodeIfPresent(FolderSelection.self, forKey: .folderSelection) ?? .none
    } else {
      // Old empty folderIDs meant every folder. Treat that as unselected so a
      // saved broad share is revoked instead of silently staying broad.
      folderSelection = folderIDs.isEmpty ? .none : .selected
    }
    if folderSelection == .selected && folderIDs.isEmpty { folderSelection = .none }
    if folderSelection != .selected { folderIDs = [] }
    if !hadSelection && isEnabled && folderSelection == .none {
      pendingRemoval = true
      pendingRevocation = false
      pendingSync = false
      lastSyncedDigest = nil
      policyRevision = max(1, savedRevision &+ 1)
    }
  }

  /// Every access-control field is part of the policy. Presentation flags,
  /// the revision and sync status are not.
  var policyFingerprint: String {
    let folders = folderIDs.map(\.uuidString).sorted().joined(separator: ",")
    return [
      isEnabled ? "1" : "0",
      includeTranscripts ? "1" : "0",
      includeSummaries ? "1" : "0",
      includeNotes ? "1" : "0",
      includeKnowledge ? "1" : "0",
      includeTasks ? "1" : "0",
      includeDocuments ? "1" : "0",
      includePeople ? "1" : "0",
      folderSelection.rawValue,
      folders
    ].joined(separator: "|")
  }
}

@MainActor
@Observable
final class BridgeShareSettingsStore {
  static let shared = BridgeShareSettingsStore()
  private static let key = "memora.bridge.share.v1"
  private let defaults: UserDefaults
  private var applyingNormalized = false

  var settings: BridgeShareSettings {
    didSet {
      guard !applyingNormalized, oldValue.policyFingerprint != settings.policyFingerprint else {
        persist()
        return
      }
      var next = settings
      next.policyRevision = max(1, oldValue.policyRevision &+ 1)
      next.lastSyncedDigest = nil
      if next.isEnabled && next.folderSelection != .none {
        next.pendingRemoval = false
        next.pendingRevocation = true
        next.pendingSync = true
      } else {
        next.pendingRemoval = true
        next.pendingRevocation = false
        next.pendingSync = false
      }
      assign(next)
    }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let data = defaults.data(forKey: Self.key),
       let saved = try? JSONDecoder().decode(BridgeShareSettings.self, from: data) {
      settings = saved
    } else {
      settings = BridgeShareSettings()
    }
  }

  func update(_ change: (inout BridgeShareSettings) -> Void) {
    var next = settings
    change(&next)
    if next.folderSelection == .selected && next.folderIDs.isEmpty { next.folderSelection = .none }
    if next.folderSelection != .selected { next.folderIDs = [] }
    settings = next
  }

  func confirmRemoval(serverRevision: Int) {
    var next = settings
    next.policyRevision = max(next.policyRevision, serverRevision)
    next.pendingRemoval = false
    next.pendingRevocation = false
    next.pendingSync = false
    next.lastSyncedDigest = nil
    assign(next)
  }

  /// The old mirror has been revoked for the current revision. Re-enabling
  /// needs a strictly newer revision so the revoked state cannot be replayed.
  func confirmRevocation(serverRevision: Int) {
    var next = settings
    if next.isEnabled && next.folderSelection != .none {
      next.policyRevision = max(next.policyRevision, serverRevision) &+ 1
      next.pendingRevocation = false
      next.pendingSync = true
      next.pendingRemoval = false
      next.lastSyncedDigest = nil
    } else {
      next.policyRevision = max(next.policyRevision, serverRevision)
      next.pendingRevocation = false
      next.pendingSync = false
      next.pendingRemoval = false
      next.lastSyncedDigest = nil
    }
    assign(next)
  }

  @discardableResult
  func markSynced(digest: String, revision: Int) -> Bool {
    guard settings.policyRevision == revision else { return false }
    var next = settings
    next.pendingRemoval = false
    next.pendingRevocation = false
    next.pendingSync = false
    next.lastSyncedDigest = digest
    assign(next)
    return true
  }

  func markSyncFailed() {
    guard settings.isEnabled, settings.folderSelection != .none else { return }
    var next = settings
    next.pendingSync = true
    assign(next)
  }

  /// Source deletion, replacement or a privacy change alters the snapshot.
  /// Treat it exactly like a narrowed share policy: revoke first, then rebuild.
  func requestContentPolicyRefresh() {
    guard settings.isEnabled, settings.folderSelection != .none else { return }
    var next = settings
    next.policyRevision = max(1, next.policyRevision &+ 1)
    next.pendingRemoval = false
    next.pendingRevocation = true
    next.pendingSync = true
    next.lastSyncedDigest = nil
    assign(next)
  }

  func requestRevisionRecovery(serverRevision: Int) {
    var next = settings
    next.policyRevision = max(next.policyRevision, max(0, serverRevision) + 1)
    next.pendingRemoval = false
    if next.isEnabled && next.folderSelection != .none {
      next.pendingRevocation = true
      next.pendingSync = true
    } else if next.isEnabled {
      next.pendingRemoval = true
      next.pendingRevocation = false
      next.pendingSync = false
    }
    next.lastSyncedDigest = nil
    assign(next)
  }

  func connectionDidChange() {
    var next = settings
    next.lastSyncedDigest = nil
    if next.isEnabled && next.folderSelection != .none {
      next.policyRevision = max(1, next.policyRevision &+ 1)
      next.pendingRemoval = false
      next.pendingRevocation = true
      next.pendingSync = true
    }
    assign(next)
  }

  private func assign(_ value: BridgeShareSettings) {
    applyingNormalized = true
    settings = value
    applyingNormalized = false
    persist()
  }

  private func persist() {
    if let data = try? JSONEncoder().encode(settings) {
      defaults.set(data, forKey: Self.key)
    }
  }
}
