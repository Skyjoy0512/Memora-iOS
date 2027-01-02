import Foundation

@main
@MainActor
struct BridgeSharePolicyChecks {
  static func main() {
    let suite = "MemoraBridgeSharePolicyChecks-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = BridgeShareSettingsStore(defaults: defaults)

    precondition(store.settings.isEnabled == false)
    precondition(store.settings.includeNotes == false)
    precondition(store.settings.includePeople == false)
    precondition(store.settings.policyRevision == 1)
    precondition(store.settings.folderSelection == .none)
    precondition(store.settings.pendingRemoval == false)
    precondition(store.settings.pendingSync == false)

    // A policy field change bumps the revision. Enabling without a folder
    // selection still requests removal and does not schedule a sync.
    store.update { $0.isEnabled = true }
    let enabledUnselected = store.settings
    precondition(enabledUnselected.policyRevision == 2)
    precondition(enabledUnselected.pendingRemoval && !enabledUnselected.pendingRevocation && !enabledUnselected.pendingSync)

    // Choosing all folders is a distinct state from unselected and starts a
    // revoke-then-rebuild policy change.
    store.update { $0.folderSelection = .all }
    let first = store.settings
    precondition(first.policyRevision == 3)
    precondition(first.pendingRevocation && first.pendingSync && !first.pendingRemoval)
    store.update { $0.lastSyncedDigest = "digest" }
    precondition(store.settings.policyRevision == 3)
    store.update { $0.includeNotes = true }
    let second = store.settings
    precondition(second.policyRevision == 4)
    precondition(second.lastSyncedDigest == nil)
    precondition(second.pendingRevocation && second.pendingSync)

    // Confirming revocation advances again so the old disabled revision cannot
    // be replayed to re-enable the mirror.
    store.confirmRevocation(serverRevision: 4)
    let afterRevoke = store.settings
    precondition(afterRevoke.policyRevision == 5)
    precondition(!afterRevoke.pendingRevocation && afterRevoke.pendingSync)

    // A late confirmation for an older revision must not clear newer work.
    store.update { $0.includeTranscripts = false }
    let newer = store.settings.policyRevision
    precondition(!store.markSynced(digest: "stale", revision: newer - 1))
    precondition(store.settings.pendingSync)
    precondition(store.markSynced(digest: "fresh", revision: newer))
    precondition(!store.settings.pendingSync && store.settings.lastSyncedDigest == "fresh")

    // Stopping sharing persists the removal request and cancels sync flags.
    store.update { $0.isEnabled = false }
    let stopped = store.settings
    precondition(stopped.policyRevision == newer + 1)
    precondition(stopped.pendingRemoval && !stopped.pendingRevocation && !stopped.pendingSync)
    store.confirmRemoval(serverRevision: stopped.policyRevision)
    precondition(!store.settings.pendingRemoval)
    precondition(store.settings.policyRevision == stopped.policyRevision)

    // Re-enabling after a pending stop still requires revoke-then-rebuild.
    store.update { $0.isEnabled = true }
    precondition(store.settings.pendingRevocation && store.settings.pendingSync)
    precondition(!store.settings.pendingRemoval)

    // Source deletion/privacy changes take the same revoke path.
    let beforeContentChange = store.settings.policyRevision
    store.requestContentPolicyRefresh()
    precondition(store.settings.policyRevision == beforeContentChange + 1)
    precondition(store.settings.pendingRevocation && store.settings.pendingSync)

    let beforeRecovery = store.settings.policyRevision
    store.requestRevisionRecovery(serverRevision: 50)
    precondition(store.settings.policyRevision == max(beforeRecovery, 51))
    precondition(store.settings.pendingRevocation && store.settings.pendingSync)

    // Persistence round-trips the revision and pending flags.
    let persistedRevision = store.settings.policyRevision
    let reloaded = BridgeShareSettingsStore(defaults: defaults)
    precondition(reloaded.settings.policyRevision == persistedRevision)
    precondition(reloaded.settings.pendingRevocation && reloaded.settings.pendingSync)
    precondition(reloaded.settings.policyFingerprint == store.settings.policyFingerprint)

    // Old decoded settings without new fields keep safe defaults.
    let legacy = Data("""
    {"isEnabled":false,"includeTranscripts":true,"includeSummaries":true,"includeNotes":false,
     "includeKnowledge":false,"includeTasks":false,"includeDocuments":false,"includePeople":false,
     "folderIDs":[],"policyRevision":7,"pendingRemoval":true}
    """.utf8)
    let decoded = try! JSONDecoder().decode(BridgeShareSettings.self, from: legacy)
    precondition(decoded.policyRevision == 7)
    precondition(decoded.pendingRemoval && !decoded.pendingRevocation && !decoded.pendingSync)
    precondition(decoded.lastSyncedDigest == nil)
    precondition(decoded.folderSelection == .none)

    // Saved settings from the old "empty means all folders" model load as
    // unselected when sharing was enabled, with a removal request and a newer
    // revision so the Mac copy is revoked before any new sync.
    let legacyEnabled = Data("""
    {"isEnabled":true,"includeTranscripts":true,"includeSummaries":true,"includeNotes":false,
     "includeKnowledge":false,"includeTasks":false,"includeDocuments":false,"includePeople":false,
     "folderIDs":[],"policyRevision":9,"pendingRemoval":false,"pendingRevocation":false,"pendingSync":false}
    """.utf8)
    let migrated = try! JSONDecoder().decode(BridgeShareSettings.self, from: legacyEnabled)
    precondition(migrated.folderSelection == .none)
    precondition(migrated.policyRevision == 10)
    precondition(migrated.pendingRemoval && !migrated.pendingRevocation && !migrated.pendingSync)
    precondition(migrated.lastSyncedDigest == nil)
    var allFolders = migrated
    allFolders.folderSelection = .all
    allFolders.folderIDs = []
    precondition(allFolders.policyFingerprint != migrated.policyFingerprint,
                 "unselected and all folders must have distinct policy fingerprints")

    let legacySelected = Data("""
    {"isEnabled":true,"folderIDs":["11111111-1111-1111-1111-111111111111"],"policyRevision":3}
    """.utf8)
    let selected = try! JSONDecoder().decode(BridgeShareSettings.self, from: legacySelected)
    precondition(selected.folderSelection == .selected && selected.folderIDs.count == 1)
    precondition(!selected.pendingRemoval)

    print("BridgeSharePolicyChecks: passed (unselected/all/selected folder state, legacy empty-to-unselected migration, revision bump, revoke/sync flags, stale sync guard, stop/re-enable, persistence and legacy decode)")
  }
}
