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
    precondition(store.settings.pendingRemoval == false)
    precondition(store.settings.pendingSync == false)

    // A policy field change bumps the revision and records both revocation
    // and sync work; a presentation flag does not.
    store.update { $0.isEnabled = true }
    let first = store.settings
    precondition(first.policyRevision == 2)
    precondition(first.pendingRevocation && first.pendingSync && !first.pendingRemoval)
    store.update { $0.lastSyncedDigest = "digest" }
    precondition(store.settings.policyRevision == 2)
    store.update { $0.includeNotes = true }
    let second = store.settings
    precondition(second.policyRevision == 3)
    precondition(second.lastSyncedDigest == nil)
    precondition(second.pendingRevocation && second.pendingSync)

    // Confirming revocation advances again so the old disabled revision cannot
    // be replayed to re-enable the mirror.
    store.confirmRevocation(serverRevision: 3)
    let afterRevoke = store.settings
    precondition(afterRevoke.policyRevision == 4)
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

    store.requestRevisionRecovery(serverRevision: 50)
    precondition(store.settings.policyRevision == 51)
    precondition(store.settings.pendingRevocation && store.settings.pendingSync)

    // Persistence round-trips the revision and pending flags.
    let reloaded = BridgeShareSettingsStore(defaults: defaults)
    precondition(reloaded.settings.policyRevision == 51)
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

    print("BridgeSharePolicyChecks: passed (revision bump, revoke/sync flags, stale sync guard, stop/re-enable, persistence and legacy decode)")
  }
}
